# Decision log

Short, dated entries. Write one whenever you choose between real alternatives.

## 2026-12-01: Warehouse engine

- **Decision:** PostgreSQL 16 in Docker.
- **Alternatives:** DuckDB (lighter, no server), BigQuery (cloud, cost and credentials).
- **Why:** Free, local, runs as a service container in GitHub Actions, and is closer to what junior roles use day to day.
- **Revisit if:** Data volume makes local loads too slow.

## 2026-12-01: Notice type

- **Decision:** Contract award notices (CAN) only.
- **Why:** They carry the winner, value and lot data needed for the questions in the README. Competition notices can be added later as a second fact table.

## 2026-12-01: Time window

- **Decision:** Calendar year 2025 (publication date 2025-01-01 to 2025-12-31). Confirmed.
- **Why:** Legacy submission closed on 31 January 2024, so 2025 notices should be eForms only. That avoids building two parsers in the first version. This is my inference from the closure dates and should be confirmed on a sample.
- **Alternatives:** 2024 (likely mixes legacy and eForms in early months), 2023 to 2025 (two formats, more volume).
- **Revisit if:** A sample of 2025 notices still shows legacy formats.

## 2026-12-01: Countries

- **Decision:** Germany, France and Austria (buyer country).
- **Why:** Two large procurement markets plus a smaller one gives contrast in volume, and keeps local runs and the CI sample manageable.
- **Revisit if:** Monthly volume for Germany or France turns out too large for local runs. In that case, narrow the date range or the notice types before dropping a country.

## 2026-12-01: Extraction method

- **Decision:** Search API with server-side filters (notice type, country, date range) as the main path. Bulk monthly packages as a fallback.
- **Why:** Bulk packages contain every country and notice type, so filtering would happen after downloading everything. The API supports incremental pulls by date, which the project requires.
- **Revisit if:** API rate limits or pagination limits make a full year impractical.

## 2026-12-01: Personal data

- **Decision:** Drop or hash personal contact fields (names, emails, phones) in the staging layer. They never reach the marts.
- **Why:** The TED legal notice says notices can contain personal data.

## Fact table grain

- **Decision:** (to fill in Phase 3) One row per awarded lot, most likely, since eForms publishes results per lot.
