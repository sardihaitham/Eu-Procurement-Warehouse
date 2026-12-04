# Findings: EU procurement awards 2025 (Germany, France, Austria)

Source: TED contract award notices published 1 Jan to 31 Dec 2025 where the buyer is in Germany, France or Austria. 97,451 distinct notices (latest version of each). All numbers come from `analysis/01_readme_questions.sql`, run on 2026-12-04 against the marts. Method and every judgement call are in [decision-log.md](decision-log.md). Read the limits at the end before quoting any number.

## How much of the data each number rests on

| Field | Notices with a usable value | Share |
|---|---|---|
| Contract value (clean) | 66,880 | 68.6% |
| Winner size | 78,203 | 80.2% |
| Number of bids (type `tenders`) | 63,881 | 65.5% |

Value is missing for 20.5% of notices, placeholder-like (0, 0.01, 1, 1234) for 10.7%, and extreme (one billion euros or more) for 0.1%. The last two are kept in the data but left out of the clean measure.

## Q1. Which countries and buyers award the most?

By number of notices, **Germany awards by far the most** (59,174), then France (32,689) and Austria (5,493). 95 notices are joint purchases across several countries.

By contract value the picture depends on how many notices carry a value:

| Country | Notices | With a clean value | Total (billion EUR) | Median (EUR) |
|---|---|---|---|---|
| France | 32,689 | 92.2% | 182.8 | 692,900 |
| Germany | 59,174 | 53.6% | 74.1 | 350,000 |
| Austria | 5,493 | 90.2% | 45.2 | 838,280 |
| Joint purchases | 95 | 91.6% | 3.0 | 8,100,340 |

**Do not read this as "France spends more than Germany".** Germany has almost twice the notices of France, but fewer than half have a usable value. Part of the gap is how buyers fill in the form, not how much they spend. The medians are more comparable than the totals, though a median over 54% of the notices is still a partial picture.

The largest buyers by reported value are central purchasing bodies and large public companies: the Austrian finance ministry (12.0 billion EUR over 44 notices), UGAP (7.7), GIP RESAH (6.1) and Île-de-France Mobilités (4.5) in France, and the German Federal Ministry of the Interior's procurement office (3.5). For framework agreements the value on a notice may be a ceiling, not money actually spent. I have not checked how many of these are frameworks.

By number of notices the top buyer is DB InfraGO (track business) with 1,523 notices, of which only 3% carry a usable value. A handful of high-volume publishers with empty values explains much of Germany's low coverage.

## Q2. Which sectors are growing or shrinking?

This counts award notices published per sector, not money. A notice that covers several sectors counts once in each.

All notices rose 7.3% from the first half (47,004) to the second (50,447). Compared with that:

- **Fastest growth:** energy products (CPV 09) +82.6% (684 to 1,249), transport services +29.9%, financial and insurance services +25.3%, laboratory and precision equipment +24.8%, sewage, refuse and environmental services +24.4%.
- **Decline:** agricultural and forestry services -12.5%, medical equipment and pharmaceuticals -11.0%, construction materials -5.9%.
- Construction work, the largest sector (about 30,000 notices), is flat (+1.2%).

The energy jump is spread over many buyers. The largest single buyer explains 52 of the 565 extra notices. Monthly energy notices peak in November (256) and in January (183). With one year of data I cannot say whether this is a trend or a seasonal pattern such as winter energy tenders. Two or more years would settle it.

## Q3. What share of contracts is won by SMEs?

Two different measures, which agree on the order of the countries.

**Winner-based:** among notices where TED reports a winner size, the share with at least one SME winner (micro, small, medium, or TED's combined `sme` code).

| Country | Winner size reported | Notices with an SME winner |
|---|---|---|
| Germany | 90.7% | 79.4% |
| Austria | 22.7% | 68.0% |
| France | 70.9% | 53.6% |

By contract nature: works 83.3%, services 69.2%, supplies 60.3%. By sector: construction work 84.2% and architecture and engineering 83.0% are highest, financial and insurance services 31.8% and medical equipment 47.1% are lowest.

**Tender-based:** among notices that report both all tenders and SME tenders, SMEs submitted 74.6% of tenders in Germany (23,331 notices), 61.8% in Austria (only 141 notices) and 55.9% in France (2,626 notices).

"At least one SME winner" is generous. A notice with several lots counts as SME even if large firms won some lots. It is not a share of contract value and I cannot compute one from this data, because winner and value lists cannot be matched up. Austria's winner-based figure rests on only 1,249 notices.

## Q4. How many bids does a typical tender get?

| Country | Notices covered | Median bids | Mean | Single-bid share | 5 or more bids |
|---|---|---|---|---|---|
| Germany | 75.1% | 3 | 4.98 | 22.8% | 32.1% |
| France | 51.3% | 2 | 4.15 | 17.9% | 24.1% |
| Austria | 46.8% | 3 | 4.50 | 26.5% | 30.5% |

By procedure, open procedures have a median of 3 bids and 17.1% single-bid tenders. **Negotiated procedures without a call for competition have a median of 1 bid and 75.6% single-bid tenders**, which is what one would expect and is a useful sanity check of the method. By nature, works attract the most bids (median 4, 9.5% single-bid) and supplies the fewest (median 2, 29.3%).

Counts are per reported entry, roughly one per lot result, and the 999 placeholder is left out. Medians and shares are safer than means, since a few counts are very large (the largest is 4,576).

## Limits

- **One year, three countries.** No trend over years, and nothing about countries outside Germany, France and Austria.
- **Award notices only.** They show what was awarded, not what was paid. Frameworks, amendments and contracts that were not awarded are outside this data.
- **Coverage differs by country and field.** Value is far less complete in Germany, winner size far less in Austria. Compare countries with coverage next to each number.
- **Cleaning rules are judgement calls.** Values below 100 euros or equal to 1234 are treated as placeholders and values of one billion euros or more as extreme. About 10,500 and 61 notices are affected. The thresholds are settings in `dbt_project.yml`.
- **Bid counts rely on pairing two lists by position.** Type codes and counts are paired only when both lists have the same length. I compared the API lists with the notice XML for two real notices (93-2025 with one lot, and 100995-2025 with two lots) and every code and count matched. The negotiated-without-call result is a further sign that the pairing works. Two notices are a spot check, not proof for all of them.
- **Zero counts are included.** A lot where no tender was received is reported with a count of 0 (lot 1 of 100995-2025 is an example). These lots are in the bid statistics. I have not yet measured how many there are.
- **Some value is probably recoverable.** In 100995-2025 the notice has no total value, but the winning tender of 309,000 euros is in the XML. The model does not use lot-level tender values, because the API flattens the lists, so some of the 20% of notices without a value could be recovered with more work.
- **Buyers are matched by name and country.** The same buyer spelled differently counts as separate buyers.
- **Source quality varies.** TED values include placeholders and a few impossible numbers. I flagged them. I did not correct them.
