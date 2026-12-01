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

## Open items (UNVERIFIED)

- [ ] Rate limits and maximum page size (check the interactive API explorer linked from the TED API docs).
- [ ] Exact query syntax and field codes for: notice type, publication date, buyer country, buyer name, winner, award value, currency, CPV, number of tenders received, SME flag.
- [ ] A real example of a contract award notice in eForms XML, to map fields.
- [ ] Typical monthly volume for the chosen countries (to confirm the slice stays small).

## Chosen slice

See [decision-log.md](decision-log.md).
