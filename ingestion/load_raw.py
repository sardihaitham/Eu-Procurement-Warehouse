"""Phase 1: extract TED contract award notices and load them, untouched, into Postgres.

What it does
------------
For each month and country in the chosen slice it:
  1. asks the TED Search API for award notices (iteration mode, so no 15,000 cap),
  2. upserts every notice into raw.ted_award_notices as JSON (idempotent: re-running
     the same month never creates duplicates),
  3. writes one row to raw.ingestion_log so we can check completeness later
     (notices reported by TED vs notices we actually stored).

Usage (from the project root, with the virtual environment active):
    python ingestion/load_raw.py --months 1          # January 2025 only (try this first)
    python ingestion/load_raw.py                      # all of 2025
    python ingestion/load_raw.py --months 1 2 3 --countries AUT
"""

import argparse
import calendar
import logging
import os
import sys
import time
from datetime import date, datetime, timezone

import psycopg
import requests
from dotenv import load_dotenv
from psycopg.types.json import Jsonb

API_URL = "https://api.ted.europa.eu/v3/notices/search"
NOTICE_TYPE = "can-standard"  # contract award notice
DEFAULT_COUNTRIES = ["DEU", "FRA", "AUT"]  # ISO alpha-3 buyer countries
DEFAULT_YEAR = 2025

# Fields we ask TED for. Names come from the official TED field list.
# Lot-level fields (winner-*, tender-value, received-submissions-*) come back as flat lists.
FIELDS = [
    "publication-number",
    "notice-identifier",
    "publication-date",
    "dispatch-date",
    "notice-type",
    "procedure-identifier",
    "procedure-type",
    "contract-nature",
    "buyer-name",
    "buyer-identifier",
    "buyer-country",
    "classification-cpv",
    "identifier-lot",
    "result-lot-identifier",
    "winner-name",
    "winner-identifier",
    "winner-size",
    "tender-value",
    "tender-value-cur",
    "received-submissions-type-val",
    "received-submissions-type-code",
    "contract-conclusion-date",
    "total-value",
    "total-value-cur",
    "result-value-notice",
    "result-value-cur-notice",
    "result-value-lot",
    "result-value-cur-lot",
]

PAGE_SIZE = 100  # TED allows up to 250; a smaller page is gentler on the API
PAUSE_SECONDS = 0.5  # polite pause between requests
MAX_ATTEMPTS = 5

log = logging.getLogger("load_raw")

DDL = """
CREATE SCHEMA IF NOT EXISTS raw;

CREATE TABLE IF NOT EXISTS raw.ted_award_notices (
    publication_number text PRIMARY KEY,
    publication_date   text,
    payload            jsonb       NOT NULL,
    ingested_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS raw.ingestion_log (
    id             bigserial PRIMARY KEY,
    country        text        NOT NULL,
    window_start   date        NOT NULL,
    window_end     date        NOT NULL,
    reported_total integer     NOT NULL,
    fetched        integer     NOT NULL,
    distinct_stored integer    NOT NULL,
    started_at     timestamptz NOT NULL,
    finished_at    timestamptz NOT NULL
);
"""

UPSERT = """
INSERT INTO raw.ted_award_notices (publication_number, publication_date, payload, ingested_at)
VALUES (%s, %s, %s, now())
ON CONFLICT (publication_number) DO UPDATE
SET publication_date = EXCLUDED.publication_date,
    payload          = EXCLUDED.payload,
    ingested_at      = now()
"""

INSERT_LOG = """
INSERT INTO raw.ingestion_log
    (country, window_start, window_end, reported_total, fetched, distinct_stored,
     started_at, finished_at)
VALUES (%s, %s, %s, %s, %s, %s, %s, now())
"""


# --------------------------------------------------------------------------- API


def month_window(year: int, month: int) -> tuple[date, date]:
    last_day = calendar.monthrange(year, month)[1]
    return date(year, month, 1), date(year, month, last_day)


def build_query(country: str, start: date, end: date) -> str:
    return (
        f"buyer-country={country} AND notice-type={NOTICE_TYPE} "
        f"AND publication-date>={start:%Y%m%d} AND publication-date<={end:%Y%m%d}"
    )


def post_with_retry(session: requests.Session, body: dict) -> dict:
    """POST to the TED API, retrying on network errors, 429 and 5xx with backoff."""
    for attempt in range(1, MAX_ATTEMPTS + 1):
        wait = 2**attempt
        try:
            response = session.post(API_URL, json=body, timeout=120)
        except requests.RequestException as exc:
            log.warning("Network error (%s). Attempt %d/%d, waiting %ds", exc, attempt, MAX_ATTEMPTS, wait)
            time.sleep(wait)
            continue

        if response.status_code == 200:
            return response.json()

        if response.status_code in (429, 500, 502, 503, 504):
            log.warning(
                "TED returned %d. Attempt %d/%d, waiting %ds",
                response.status_code, attempt, MAX_ATTEMPTS, wait,
            )
            time.sleep(wait)
            continue

        # Anything else (for example a bad field name) will not fix itself by retrying.
        raise RuntimeError(f"TED API error {response.status_code}: {response.text[:1500]}")

    raise RuntimeError(f"Giving up after {MAX_ATTEMPTS} attempts")


def fetch_notices(session: requests.Session, country: str, start: date, end: date):
    """Yield (reported_total, notices_page) pages until the window is exhausted."""
    body = {
        "query": build_query(country, start, end),
        "fields": FIELDS,
        "limit": PAGE_SIZE,
        "paginationMode": "ITERATION",
    }
    seen = 0
    while True:
        data = post_with_retry(session, body)
        notices = data.get("notices", [])
        total = data.get("totalNoticeCount", 0)
        if not notices:
            return
        seen += len(notices)
        yield total, notices

        token = data.get("iterationNextToken")
        if not token or seen >= total:
            return
        body["iterationNextToken"] = token
        time.sleep(PAUSE_SECONDS)


# ---------------------------------------------------------------------- Database


def connect() -> psycopg.Connection:
    load_dotenv()  # reads the .env file in the project root
    return psycopg.connect(
        host=os.getenv("POSTGRES_HOST", "localhost"),
        port=os.getenv("POSTGRES_PORT", "5432"),
        dbname=os.environ["POSTGRES_DB"],
        user=os.environ["POSTGRES_USER"],
        password=os.environ["POSTGRES_PASSWORD"],
    )


def load_window(conn, session, country: str, start: date, end: date) -> None:
    started_at = datetime.now(timezone.utc)
    reported_total = 0
    fetched = 0
    stored_ids: set[str] = set()

    for total, notices in fetch_notices(session, country, start, end):
        reported_total = total
        rows = []
        for notice in notices:
            pub_number = notice.get("publication-number")
            if not pub_number:
                log.warning("Skipping a notice without publication-number: %s", str(notice)[:200])
                continue
            rows.append((pub_number, notice.get("publication-date"), Jsonb(notice)))
            stored_ids.add(pub_number)
        with conn.cursor() as cur:
            cur.executemany(UPSERT, rows)
        fetched += len(notices)

    with conn.cursor() as cur:
        cur.execute(
            INSERT_LOG,
            (country, start, end, reported_total, fetched, len(stored_ids), started_at),
        )
    conn.commit()

    status = "OK" if len(stored_ids) == reported_total else "MISMATCH"
    log.info(
        "%s %s..%s: TED reports %d, fetched %d, distinct stored %d [%s]",
        country, start, end, reported_total, fetched, len(stored_ids), status,
    )


# -------------------------------------------------------------------------- Main


def main() -> int:
    parser = argparse.ArgumentParser(description="Load TED award notices into raw.ted_award_notices")
    parser.add_argument("--year", type=int, default=DEFAULT_YEAR)
    parser.add_argument("--months", type=int, nargs="+", default=list(range(1, 13)))
    parser.add_argument("--countries", nargs="+", default=DEFAULT_COUNTRIES)
    args = parser.parse_args()

    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")

    with connect() as conn, requests.Session() as session:
        with conn.cursor() as cur:
            cur.execute(DDL)
        conn.commit()

        for month in args.months:
            start, end = month_window(args.year, month)
            for country in args.countries:
                load_window(conn, session, country, start, end)

    log.info("Done.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
