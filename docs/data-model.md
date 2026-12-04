# Data model (approved and built, 2026-12-04)

Status: **approved on 2026-12-04; marts written, first run on real data pending.** Designed before any marts SQL so the grain and the rules were agreed first, then revised after the pre-build data checks (see "Findings from the pre-build checks").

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

**Grain: one row per distinct award notice, latest published version only** (97,451 rows for 2025; 51 older versions of republished notices are left out).

| Column | Meaning |
|---|---|
| `publication_number` | Degenerate dimension (the notice's own id) |
| `publication_date_key`, `buyer_key`, `buyer_country_key`, `cpv_division_key`, `procedure_type_key`, `contract_nature_key` | Keys to the dimensions |
| `total_value_eur` | Total value as reported, only when every listed currency is EUR and the value is known. Otherwise NULL. Includes placeholder-like values |
| `total_value_quality` | `missing`, `not_eur`, `placeholder_like` (below 100 euros, or exactly 1234), `extreme` (one billion euros or more) or `ok` |
| `total_value_eur_clean` | The value for `ok` rows only. Use this for spend figures |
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
| `dim_procedure_type` | code | The 8 codes seen in the data (open, restricted, neg-w-call, neg-wo-call, comp-dial, innovation, oth-single, oth-mult) with labels, plus `UNKNOWN` | Static seed file |
| `dim_contract_nature` | code | works, services, supplies, plus `MIXED` (several natures in one notice) and `UNKNOWN` | Static seed file |
| `dim_submission_type` | TED code | The 13 codes of TED's received-submission-type list with their meanings | Static seed file |

## Rules carried over from staging

- A joint purchase is never counted as one country's spending: its country is `MULTI`.
- Its sector works the same way: one CPV division gives that division, several give `MIXED`.
- Unknown stays unknown. A missing value is NULL, never 0 or false.
- Value is only summed in euros. No currency conversion is attempted.
- Republished notices: only the latest version of each `notice-identifier` reaches the marts. Staging keeps every version and flags the latest one.
- Contract nature follows the CPV pattern: one distinct nature gives that nature, several give `MIXED`.
- `result-value-notice` and `result-value-lot` are not used (see findings).
- Staging keeps no winner names, so there is no supplier dimension in this version.

## Not in this version

- **`dim_supplier`.** Winner names and values come as flat lists that cannot be matched up, and supplier analysis is not one of the four questions. It needs the notice XML (Option B in the decision log).
- **Currency conversion.**
- **Year-over-year trends.** The slice covers one year only.

## Findings from the pre-build checks (2026-12-04)

Run on the full 2025 load (97,502 notices).

- **Republished notices.** 97,451 distinct `notice-identifier` values for 97,502 notices: 51 identifiers appear twice. In 50 of 51 pairs the two versions have different publication dates, so the later publication is the current version. In 3 pairs the total value differs (for example 318,000 and 350,034), and in some pairs only the later version has a value. **Rule:** keep the version with the latest publication date, with the higher publication number as tie-break.
- **Value measure.** `total-value` is filled for 77,668 notices (79.7%). `result-value-notice` is filled for 58,646 and never fills a notice that has no `total-value` (0 such notices), so it adds no coverage. `result-value-lot` is filled for only 18,337 (18.8%). **Rule:** `total_value` stays the only value measure. About 20% of notices have no value, so every spend figure needs a coverage note.
- **Agreement of the two value fields.** Where both exist, 46,282 are textually equal and 12,364 differ as text. The examples seen differ only by trailing zeros (`320646.7` and `320646.70`), so they are likely numerically equal. A numeric comparison is still to do.
- **Currency.** 87,381 notices list EUR only. About 40 list GBP, USD, BGN, CHF, CNY, USN or a mix. **Rule:** `total_value_eur` is filled only when all listed currencies are EUR. Staging currently reads the first listed currency, which would wrongly accept a `["EUR","GBP"]` notice, so it must change.
- **Procedure type.** 8 codes plus 996 notices (1.0%) with none.
- **Contract nature.** Always filled. 96,250 notices have one nature, 1,227 have two and 25 have three. Staging currently reads the first listed nature, so 1,252 notices (1.3%) would be mislabelled. **Rule:** `MIXED` when more than one distinct nature is listed.
- **Buyer identifier.** Filled for 99.9% of notices. A possible buyer key, still to evaluate against the name-based key.

## Still open

- [x] Placeholder-looking values: measured on the real data, see the decision log (2026-12-04, placeholder values). Flag and clean measure added.
- [x] 61 notices report a value of one billion euros or more: flagged `extreme` and kept out of the clean measure (decision log, 2026-12-04, extreme values). Revisit the one billion threshold if the README spend figures look wrong.
- [ ] Numeric comparison of `total-value` and `result-value-notice`.
- [ ] Buyer key: built as name plus country. Test `buyer-identifier` as an alternative: how many names share one identifier, and the reverse.
