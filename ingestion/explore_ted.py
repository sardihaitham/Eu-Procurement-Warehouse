"""First exploration of the TED Search API (Phase 1, step 1).

Goal: confirm that the query works and see what an award notice looks like.
Run from the project root:  python ingestion/explore_ted.py
"""

import json
import sys
from pathlib import Path

import requests

URL = "https://api.ted.europa.eu/v3/notices/search"
COUNTRIES = ["DEU", "FRA", "AUT"]  # ISO alpha-3 codes: Germany, France, Austria
NOTICE_TYPE = "can-standard"  # contract award notice (to be confirmed by this test)
DATE_FROM = "20250101"
DATE_TO = "20250131"

FIELDS = [
    "publication-number",
    "publication-date",
    "notice-type",
    "buyer-name",
    "buyer-country",
    "classification-cpv",
    "winner-name",
    "total-value",
    "total-value-cur",
    "procedure-identifier",
]


def search(country: str, limit: int, fields: list[str]) -> dict:
    query = (
        f"buyer-country={country} AND notice-type={NOTICE_TYPE} "
        f"AND publication-date>={DATE_FROM} AND publication-date<={DATE_TO}"
    )
    body = {
        "query": query,
        "fields": fields,
        "page": 1,
        "limit": limit,
        "paginationMode": "PAGE_NUMBER",
    }
    response = requests.post(URL, json=body, timeout=60)
    if response.status_code != 200:
        print(f"ERROR {response.status_code} for {country}:")
        print(response.text[:2000])
        sys.exit(1)
    return response.json()


def main() -> None:
    print(f"Award notices published {DATE_FROM} to {DATE_TO}\n")

    # 1) How many notices per country? (volume check)
    for country in COUNTRIES:
        result = search(country, limit=1, fields=["publication-number"])
        print(f"{country}: {result.get('totalNoticeCount')} notices")

    # 2) Look at a few full records for Germany
    print("\nSample records for DEU:\n")
    sample = search("DEU", limit=3, fields=FIELDS)
    print(json.dumps(sample.get("notices", []), indent=2, ensure_ascii=False))

    # 3) Save the raw response (the data/ folder is ignored by git)
    out_dir = Path("data")
    out_dir.mkdir(exist_ok=True)
    out_file = out_dir / "sample_response.json"
    out_file.write_text(json.dumps(sample, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"\nSaved raw response to {out_file}")


if __name__ == "__main__":
    main()
