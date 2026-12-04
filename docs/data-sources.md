# Data source notes

Researched 2026-12-01 from official TED documentation. Items marked **UNVERIFIED** still need checking in Phase 1.

## Access options

| Option | What it is | Auth | Good for |
|---|---|---|---|
| [TED Search API](https://docs.ted.europa.eu/api/latest/search.html) | `POST /v3/notices/search`, expert queries over published notices | None for published notices | Filtered, incremental pulls (country, notice type, date) |
| [Bulk XML packages](https://ted.europa.eu/en/help/data-reuse) | Daily and monthly `.tar.gz` packages of all notices | None | Fixed historical backfill |
| RSS feeds | Latest notices by business sector | None | Not useful here |

Notes:
- The Search API [does not require a key](https://docs.ted.europa.eu/api/latest/index.html). Keys are only for unpublished notices.
- Daily packages are available on publication days (Mon to Fri) by 9:30. Monthly packages are ready by 9:30 on the fifth working day of the following month.
- [Direct links](https://docs.ted.europa.eu/reuse/download-direct.html): `/packages/notice/daily/{yyyynnnnn}` and `/packages/notice/monthly/{yyyy-n}`. The docs contain small inconsistencies in the examples, so test a real URL before relying on the pattern.
- Bulk packages contain every country and notice type, so any country filter happens after download. The API can filter on the server side.
- TED keeps published notices public for 10 years, then moves them to a non-public archive.

## Format: legacy vs eForms

Source: [eForms FAQ](https://docs.ted.europa.eu/eforms-common/FAQ/index.html).

- eForms and the new TED API entered production on 14 November 2022.
- Legacy submission closed on 31 January 2024. After that, new notices are eForms only.
- Notices published in early 2024 can still be legacy, because they were submitted before the cutoff.
- Publication numbers: legacy IDs have 6 digits, eForms up to 8. Normalise before joining.
- eForms notices in one procedure share a Procedure Identifier. Legacy notices have none.
- Every eForms notice has at least one lot (`LOT-XXXX`). Results are published per lot.
- Change and modification notices restate the full state, so counting every version double-counts.
- Republished notices keep the Notice ID but get a new Publication ID, so deduplicate on Notice ID.
- Unpublished values can appear masked (for example "unpublished" or -1).
- Record the SDK version per notice. Field semantics changed between versions (for example BT-634 from SDK 1.14).
- Keep dispatch date separate from publication date.

## Licence and reuse

Source: [TED legal notice](https://ted.europa.eu/en/legal-notice).

- Procurement notices can be reused commercially or non-commercially under a 2011 Commission Decision.
- TED editorial content is CC BY 4.0. Cite TED as the source in the README.
- Notices can contain personal data (contact names, emails, and in rare cases a tenderer who is a natural person). Do not publish raw personal contact fields in marts or screenshots. Drop or hash them in staging.
- The TED logo cannot be used without permission, so do not put it in the repo.

## Verified by a real query (2026-12-01)

- Endpoint `POST https://api.ted.europa.eu/v3/notices/search` works without a key.
- Query that works: `buyer-country=DEU AND notice-type=can-standard AND publication-date>=20250101 AND publication-date<=20250131`. Countries use ISO alpha-3 codes (DEU, FRA, AUT).
- `can-standard` returns contract award notices.
- January 2025 volume: DEU 4,812, FRA 3,964, AUT 567 (9,343 in total).
- Responses are one record per notice. Lot-level fields come back as flat lists, often with repeated values. Names such as `buyer-name` are keyed by language (`{"deu": ["..."]}`). Dates carry a timezone suffix (`2025-01-02+01:00`).
- Very low values exist (one notice had `total-value` 0.1), so value tests are needed.

## Fields we request

From the [official TED field list](https://docs.ted.europa.eu/ODS/latest/reuse/field-list.html). All 23 fields in the first loader version were accepted by the API during the full 2025 load. The four `result-value-*` fields were added afterwards and have not been loaded yet.

| Meaning | Field | Status |
|---|---|---|
| Notice id, dates, type, procedure | `publication-number`, `publication-date`, `notice-type`, `procedure-identifier` | Loaded |
| Buyer, CPV, winner, total value | `buyer-name`, `buyer-country`, `classification-cpv`, `winner-name`, `total-value`, `total-value-cur` | Loaded |
| Number of tenders received (lot level) | `received-submissions-type-val`, with the code in `received-submissions-type-code` | Loaded, see below |
| Winner SME status | `winner-size` | Loaded |
| Winner id, buyer id | `winner-identifier`, `buyer-identifier` | Loaded |
| Tender value per lot | `tender-value`, `tender-value-cur` | Loaded |
| Lot ids | `identifier-lot`, `result-lot-identifier` | Loaded |
| Dispatch and award dates | `dispatch-date`, `contract-conclusion-date` | Loaded |
| Procedure type, contract nature | `procedure-type`, `contract-nature` | Loaded |
| Result value (notice and lot level) | `result-value-notice`, `result-value-lot` and their `-cur-` currency fields | Added, not loaded yet |

## Findings from the first full load (2026-12-02)

- 97,502 distinct award notices for 2025 across the three countries, in 39 logged windows (36 months plus 3 from the January test run). Every window matched the count TED reported.
- Four January notices matched two countries, so they were stored once. Joint purchases are the likely cause.
- Fill rates in January 2025 (9,339 notices): winner id 92%, number of tenders 93%, total value 75%, winner SME size 61%, tender value 60%. About 1 notice in 4 has no total value, so spend figures need a coverage caveat.
- Each tender count carries a type code, so a count means nothing without its code. The [`received-submission-type` code list](https://docs.ted.europa.eu/eforms/latest/reference/code-lists/received-submission-type.html) includes:
  - `tenders`: tenders in general
  - `t-esubm`: tenders submitted electronically
  - `t-sme`, `t-micro`, `t-small`, `t-med`, `t-large`: tenders by size of tenderer
  - `t-oth-eea`, `t-no-eea`: tenderers from other EEA countries and from outside the EEA
  - `t-verif-inad`, `t-verif-inad-low`, `t-no-verif`: inadmissible or not yet verified tenders
  - `part-req`: requests to participate
- Many notices report only some codes. In the first sample, one notice had only `t-esubm` and no `tenders` count. "Number of bids" must therefore be defined per code, for example only rows with code `tenders`, and coverage reported.
- Tender counts and their type codes do not always line up. 569 of 97,502 notices (about 0.6%) cannot be paired: 564 have counts but no codes at all, and 5 have one more count than codes. Another 2,858 notices report no counts. Counts are only paired with codes when the lengths match. Even then, position pairing is plausible but not yet checked against the notice XML.
- Usable "number of bids" (type code `tenders`, lists aligned, whole number): 63,881 of 97,502 notices (65.5%).
- Tender counts arrive as text. Some whole numbers carry a decimal point (`3.0`), and `-1` appears 5,167 times as a placeholder for unpublished counts.
- Negative total values: 173 notices carry exactly -1 (TED's placeholder for unpublished values) and 4 carry large negative numbers that look like sign mistakes.
- Joint purchases: 82 notices list a first buyer country outside Germany, France and Austria, some with up to 39 countries listed. A joint purchase is a notice that lists more than one distinct buyer country.
- The size codes (`t-sme`, `t-micro` and so on) allow an "SME share of tenders received" measure. It complements the winner-based measure from `winner-size`.
- Winner size has five codes: large, medium, small, micro and `sme`, the combined code for micro, small or medium ([code list](https://docs.ted.europa.eu/eforms/latest/reference/code-lists/economic-operator-size.html)). Winner size is filled for 91% of German notices, 71% of French and 23% of Austrian ones, so SME shares by country rest on very different coverage.

## Open items

- [x] Check position pairing against the XML of a few notices whose lists have the same length and several different type codes. Done for 93-2025 (one lot) and 100995-2025 (two lots, five codes in lot 2): the API lists follow the XML document order, lot by lot, and every code matched its count. A spot check of two notices.
- [ ] Measure how many notices have a usable `tenders` count (aligned lists and a whole number).
- [ ] Compare fill rates of `result-value-notice` and `result-value-lot` against `total-value`, then choose the main value measure.
- [ ] Rate limits are still not documented. The loader pauses between requests and retries on 429 and 5xx responses. The full-year run finished without errors.
- [ ] Check whether the other lot-level lists (winner, tender value) ever line up with each other (see the decision log).

## Chosen slice

See [decision-log.md](decision-log.md).
