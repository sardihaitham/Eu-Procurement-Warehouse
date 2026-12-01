# Decision log

Short, dated entries. Write one whenever you choose between real alternatives.

## 2026-12-01: Warehouse engine

- **Decision:** PostgreSQL 16 in Docker.
- **Alternatives:** DuckDB (lighter, no server), BigQuery (cloud, cost and credentials).
- **Why:** Free, local, runs as a service container in GitHub Actions, and is closer to what junior roles use day to day.
- **Revisit if:** Data volume makes local loads too slow.

## 2026-12-01: Scope of data

- **Decision:** (to fill) Which years, countries and notice types.
- **Draft thinking:** Start with contract award notices, 1 to 2 years, a handful of countries.
- **Why:** Award notices carry the supplier and value data needed for spend analysis, and a small slice keeps CI and iteration fast.

## 2026-12-01: Fact table grain

- **Decision:** (to fill in Phase 3) One row per awarded contract or one row per lot.
