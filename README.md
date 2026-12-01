# EU Procurement Intelligence Warehouse

An end-to-end ELT pipeline and dimensional warehouse built on public EU procurement data from [TED (Tenders Electronic Daily)](https://ted.europa.eu).

**Status:** Phase 0 (scoping and setup). Nothing below the "Planned" line works yet.

## Questions this warehouse will answer

1. Which countries and buyers award the most contract value?
2. Which sectors (CPV codes) are growing or shrinking?
3. What share of contracts is won by SMEs?
4. How many bids does a typical tender receive, by country and sector?

## Architecture (planned)

```
TED API / bulk files  ->  Python ingestion  ->  Postgres (raw)  ->  dbt (staging -> marts)  ->  analytics / BI
                                                      ^                       ^
                                              Docker Compose           dbt tests + GitHub Actions CI
```

## Stack

| Layer | Tool |
|---|---|
| Ingestion | Python 3.11+ |
| Warehouse | PostgreSQL 16 (Docker) |
| Transformation | dbt-core + dbt-postgres |
| Quality | dbt tests, sqlfluff |
| Orchestration | Docker Compose (Airflow as a later stretch) |
| CI | GitHub Actions |

## Repository layout

```
ingestion/   Python extract-and-load code
dbt/         dbt project (staging, marts, tests)
docker/      Dockerfiles and DB init scripts
docs/        Decision log, data source notes, data model
.github/     CI workflows
```

## Quick start

```bash
cp .env.example .env
docker compose up -d
```

This starts Postgres only for now. Ingestion and dbt containers arrive in later phases.

## Roadmap

- [ ] Phase 0: Scope and setup (in progress)
- [ ] Phase 1: Extract and load
- [ ] Phase 2: Staging models in dbt
- [ ] Phase 3: Dimensional modeling
- [ ] Phase 4: Testing and documentation
- [ ] Phase 5: Containerize everything
- [ ] Phase 6: CI with GitHub Actions
- [ ] Phase 7: Polish and publish

## Docs

- [Decision log](docs/decision-log.md)
- [Data source notes](docs/data-sources.md)

## License

MIT (to be confirmed).
