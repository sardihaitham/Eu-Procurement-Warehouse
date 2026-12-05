# EU Procurement Intelligence Warehouse

[![CI](https://github.com/sardihaitham/eu-procurement-warehouse/actions/workflows/ci.yml/badge.svg)](https://github.com/sardihaitham/eu-procurement-warehouse/actions/workflows/ci.yml)

An end-to-end ELT pipeline and dimensional warehouse built on public EU procurement data from [TED (Tenders Electronic Daily)](https://ted.europa.eu): contract award notices published in 2025 by buyers in Germany, France and Austria (97,451 distinct notices).

**Status:** complete (version 1.0). Extract, load, staging, dimensional model, tests, analysis, containers and CI all work (see the [roadmap](#roadmap)).

## What it answers

The full write-up, with the coverage and limits next to every number, is in [docs/findings.md](docs/findings.md). In short:

| Question | Short answer (2025, Germany, France, Austria) |
|---|---|
| Which countries and buyers award the most? | Germany has the most notices (59,174), but only 54% carry a usable value, against 92% for France. By reported value France is first (182.8 billion EUR), so totals cannot be compared across countries without the coverage. |
| Which sectors are growing or shrinking? | All notices rose 7.3% from the first half to the second. Energy products rose 83%, spread over many buyers. One year cannot separate a trend from a seasonal pattern. |
| What share of contracts is won by SMEs? | Among notices that report a winner size, 79% in Germany, 68% in Austria and 54% in France have at least one SME winner. A second measure, SME share of tenders received, gives the same order. |
| How many bids does a typical tender get? | A median of 3 in Germany and Austria and 2 in France (lots where no tender was received count as 0). Negotiated procedures without a call for competition have a median of 1 bid and 76% single-bid tenders. |

![Reported contract value by buyer country](docs/img/value-by-country.png)

The chart shows why coverage has to sit next to every total: Germany has the most notices, but fewer than half of them carry a usable value.

## Architecture

```
TED Search API  ->  Python ingestion  ->  Postgres raw (JSON)  ->  dbt staging  ->  dbt marts (star schema)  ->  SQL analysis
                                                  ^                       ^
                                          Docker Compose        dbt tests (data quality)

(Postgres, ingestion and dbt all run as Docker Compose services.)
```

| Layer | Tool |
|---|---|
| Ingestion | Python 3.13, `requests`, `psycopg` |
| Warehouse | PostgreSQL 16 (Docker) |
| Containers | Docker Compose: Postgres, plus on-demand `ingest` and `dbt` jobs in one Python 3.13 image |
| Transformation | dbt-core 1.12 and dbt-postgres 1.11 |
| Quality | dbt tests: generic and singular SQL tests, with warn and error severities |
| CI | GitHub Actions: builds the warehouse from scratch and runs every test on each push |

Why it is built this way, including the alternatives I rejected, is in the [decision log](docs/decision-log.md).

## Data model

Two fact tables with different grains, one bridge table and seven dimensions. Full detail in [docs/data-model.md](docs/data-model.md).

```mermaid
erDiagram
    dim_date ||--o{ fct_award_notices : "published on"
    dim_buyer ||--o{ fct_award_notices : "awarded by"
    dim_country ||--o{ fct_award_notices : "buyer country"
    dim_cpv_division ||--o{ fct_award_notices : "main sector"
    dim_procedure_type ||--o{ fct_award_notices : "procedure"
    dim_contract_nature ||--o{ fct_award_notices : "nature"

    fct_award_notices ||--o{ bridge_notice_cpv : "touches"
    dim_cpv_division ||--o{ bridge_notice_cpv : "sector"

    fct_award_notices ||--o{ fct_tender_counts : "reports"
    dim_submission_type ||--o{ fct_tender_counts : "counted as"
    dim_date ||--o{ fct_tender_counts : "published on"
    dim_country ||--o{ fct_tender_counts : "buyer country"
    dim_cpv_division ||--o{ fct_tender_counts : "main sector"
```

- `fct_award_notices`: one row per distinct award notice (latest published version only).
- `fct_tender_counts`: one row per notice and trusted tender-count entry. A separate table, because joining it into the notice table would multiply rows and inflate every value total.
- `bridge_notice_cpv`: a notice can cover several sectors.

## Data quality decisions

The source data has real problems, and the model handles them in the open instead of hiding them. Each item is a dated entry in the [decision log](docs/decision-log.md).

- **Republished notices:** 51 notices appear twice under different publication numbers. Only the latest version reaches the marts.
- **Placeholder values:** about 10,500 notices report a total value below 100 euros (0, 0.01 and 1 are common). They stay in `total_value_eur`, flagged in `total_value_quality`. Spend figures use `total_value_eur_clean`.
- **Extreme values:** 61 notices report one billion euros or more, including 2,147,483,647 (the largest 32-bit integer). They are flagged and left out of the clean measure.
- **Joint purchases** across several countries are never counted as one country's spending (`MULTI`), and notices with several sectors or contract natures become `MIXED`.
- **Missing is not false:** a notice without winner size information has NULL SME flags, not "no SME".
- **A bug caught by cross-checking:** my first SME flag ignored TED's combined `sme` code and made France look far lower than it is. Two measures disagreeing exposed it. The lesson is in the decision log.

## Quick start

You need Docker Desktop and Git. Nothing else is installed on your computer: ingestion and dbt run in containers. These commands are tested on Windows PowerShell.

```powershell
git clone https://github.com/sardihaitham/eu-procurement-warehouse.git
cd eu-procurement-warehouse

copy .env.example .env                 # then edit the password in .env
docker compose up -d postgres          # starts Postgres and waits until it is healthy
docker compose run --rm ingest         # loads all of 2025, about 10 minutes
docker compose run --rm dbt            # seeds, models and tests (dbt build), about 2 minutes
```

`dbt build` ends with one warning on purpose. It reports two tender counts (`-2` and `0.3`) that are bad in the source data. The model flags them and does not fix them.

Then run the analysis:

```powershell
Get-Content analysis\01_readme_questions.sql | docker compose exec -T postgres psql -U warehouse -d procurement
```

Other commands work the same way:

```powershell
docker compose run --rm dbt dbt test                                     # tests only
docker compose run --rm ingest python ingestion/load_raw.py --months 1   # one month only
```

### Without containers

You can also run the tools directly with Python 3.13 (dbt does not support the newest Python versions yet):

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
. .\scripts\load-env.ps1             # loads .env into this PowerShell session
python ingestion\load_raw.py
cd dbt
dbt build
```

On Linux or macOS use `set -a; source .env; set +a` in place of the PowerShell script, and note that I have not tested that.

## Repository layout

```
ingestion/   Python extract-and-load code (TED API -> raw JSON in Postgres)
dbt/         dbt project: staging, marts, seeds, tests
analysis/    SQL that answers the four questions, plus follow-up checks
docker/      Dockerfile for the Python tools, Postgres init scripts
docs/        Findings, data model, decision log, data source notes
scripts/     Helper scripts (PowerShell env loader, data checks, results chart)
```

## Roadmap

- [x] Phase 0: Scope and setup
- [x] Phase 1: Extract and load (97,502 notices loaded, every window matches TED's reported count)
- [x] Phase 2: Staging models in dbt
- [x] Phase 3: Dimensional modeling
- [x] Phase 4: Testing, analysis and findings
- [x] Phase 5: Containerize ingestion and dbt with Docker Compose (the full dbt build passes inside the container)
- [x] Phase 6: CI with GitHub Actions (every push builds the warehouse from scratch on a one-month sample and runs all tests)
- [x] Phase 7: Polish and release (MIT licence, results chart, version 1.0)

## Known limits

- One year and three countries. No trends over years.
- Award notices show what was awarded, not what was paid.
- Bid counts pair two TED lists by position. I checked this against the notice XML of two real notices (one lot, and two lots with different counts) and both matched exactly, but two notices are a spot check, not proof for all 97,451.
- Buyers are matched by name and country, so the same buyer spelled differently counts as separate buyers.
- Value and winner-size coverage differ by country. Read the coverage next to every number.

## Docs

- [Findings](docs/findings.md)
- [Data model](docs/data-model.md)
- [Decision log](docs/decision-log.md)
- [Data source notes](docs/data-sources.md)

## Data and licence

Data comes from [TED](https://ted.europa.eu) and is reused under the terms in the [TED legal notice](https://ted.europa.eu/en/legal-notice). Please cite TED as the source. Notices can contain personal data, so staging keeps only counts of winner names, not the names. This repository is not affiliated with the European Union, and it does not use the TED logo.

Code licence: [MIT](LICENSE). The licence covers the code in this repository. The TED data keeps its own terms, linked above.
