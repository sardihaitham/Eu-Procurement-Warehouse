# Data model (proposed, 2026-12-03)

Status: **proposed, not built yet.** Written before any marts SQL so the grain and the rules are agreed first.

## Questions the model must answer

| Question (from the README) | Facts used | Dimensions used |
|---|---|---|
| Which countries and buyers award the most contract value? | `fct_award_notices` | `dim_country`, `dim_buyer`, `dim_date` |
| Which sectors (CPV) are growing or shrinking? | `fct_award_notices`, `bridge_notice_cpv` | `dim_cpv_division`, `dim_date` |
| What share of contracts is won by SMEs? | `fct_award_notices` (winner flags), `fct_tender_counts` (SME tenders) | `dim_country`, `dim_cpv_division`, `dim_submission_type` |
| How many bids does a typical tender get? | `fct_tender_counts` | `dim_country`, `dim_cpv_division`, `dim_submission_type` |

With one year of data (2025), "growing" means a trend across months, not year over year.

## Diagram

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

## Fact tables

### fct_award_notices

**Grain: one row per award notice.**

| Column | Meaning |
|---|---|
| `publication_number` | Degenerate dimension (the notice's own id) |
| `publication_date_key`, `buyer_key`, `buyer_country_key`, `cpv_division_key`, `procedure_type_key`, `contract_nature_key` | Keys to the dimensions |
| `total_value_eur` | Total value, only when the currency is EUR and the value is known. Otherwise NULL |
| `distinct_winner_count` | Number of distinct winner names |
| `has_sme_winner`, `has_large_winner` | NULL when TED gave no winner size, never false by default |
| `is_joint_purchase` | True when the notice lists several buyer countries |

### fct_tender_counts

**Grain: one row per notice and tender-count entry, only where the count can be trusted** (code and count lists have the same length and the count is a whole number).

| Column | Meaning |
|---|---|
| `publication_number`, `list_position` | Identify the entry |
| `publication_date_key`, `buyer_key`, `buyer_country_key`, `cpv_division_key` | Keys copied from the notice |
| `submission_type_key` | What was counted (all tenders, SME tenders, electronic tenders, ...) |
| `tender_count` | The count |

This is a second fact table because it has a different grain. Joining it into the notice table would multiply rows and inflate every value total.

### bridge_notice_cpv

One row per notice and CPV division. A notice can touch several sectors, so this table answers "how many notices touch sector X" without splitting a contract value across sectors.

## Dimensions

| Dimension | Key | Contents | History |
|---|---|---|---|
| `dim_date` | `date_key` (yyyymmdd) | Every date in 2025: month, quarter, week, weekday | None needed |
| `dim_buyer` | hash of normalized name and country | Buyer name, buyer country | Type 1 (overwrite). Names are matched after lowercasing and trimming, so different spellings of one buyer stay separate rows |
| `dim_country` | ISO alpha-3 code | Country name, `in_slice` flag, plus the value `MULTI` for joint purchases | Static seed file |
| `dim_cpv_division` | two-digit CPV division | Division name from the official CPV list, plus `MIXED` (several divisions) and `UNKNOWN` | Static seed file |
| `dim_procedure_type` | code | Procedure type code and label | Static seed file |
| `dim_contract_nature` | code | works, services, supplies | Static seed file |
| `dim_submission_type` | TED code | The 13 codes of TED's received-submission-type list with their meanings | Static seed file |

## Rules carried over from staging

- A joint purchase is never counted as one country's spending: its country is `MULTI`.
- Its sector works the same way: one CPV division gives that division, several give `MIXED`.
- Unknown stays unknown. A missing value is NULL, never 0 or false.
- Value is only summed in euros. No currency conversion is attempted.
- Staging keeps no winner names, so there is no supplier dimension in this version.

## Not in this version

- **`dim_supplier`.** Winner names and values come as flat lists that cannot be matched up, and supplier analysis is not one of the four questions. It needs the notice XML (Option B in the decision log).
- **Currency conversion.**
- **Year-over-year trends.** The slice covers one year only.

## Open checks before building

- [ ] Currency mix of `total_value`: how many notices are not in EUR?
- [ ] Fill rates of `buyer-identifier`, `procedure-type` and `contract-nature`, and what values the last two take.
- [ ] Fill rates of `result-value-notice` and `result-value-lot` against `total-value`. A better-filled value field would raise the 75% value coverage.
- [ ] Republished notices: do any notices appear twice under different publication numbers? This needs `notice-identifier`, which the loader did not request until now.
