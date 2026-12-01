# Data source notes

Fill this in during Phase 0 exploration. Verify everything against the current official documentation, since TED formats changed with the move to eForms.

## Candidates

| Source | Where to look | Notes to record |
|---|---|---|
| TED API | TED developer documentation (ted.europa.eu) | Auth needs, rate limits, query syntax, pagination, response format |
| TED bulk downloads | TED open data / data downloads pages | File format (XML), packaging, update frequency |
| EU Open Data Portal | data.europa.eu | Any pre-processed procurement datasets |

## Questions to answer before Phase 1

- [ ] Which notice types exist, and which one is the core (likely contract award notices)?
- [ ] Which format applies to the date range I chose (legacy vs eForms)?
- [ ] Is there a free API key or registration step?
- [ ] What are the rate limits and maximum page size?
- [ ] Which fields give buyer, supplier, value, currency, CPV code, country, award date, number of bids?
- [ ] How are lots represented?

## Chosen slice

- Years: TBD
- Countries: TBD
- Notice types: TBD
