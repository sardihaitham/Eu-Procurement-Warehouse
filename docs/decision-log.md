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

## 2026-12-02: Source granularity and fact table grain

- **Decision:** One row per award notice (Option A). The raw layer stores each API record as JSON, untouched. The fact table will have one row per award notice. Winners and CPV codes go into bridge tables unpacked by dbt.
- **Alternative:** One row per lot result (Option B), built from each notice's XML.
- **Why:** The Search API returns one flat record per notice. January 2025 alone has 9,343 notices for the three countries, so Option B would mean roughly 110,000 separate XML downloads over the year, with unknown rate limits. Option A is a few hundred requests.
- **Known limitation:** Lot-level fields (winner, tender value, number of tenders received) come back as flat lists. The API does not guarantee that the lists line up position by position, so exact per-lot values and per-lot supplier shares cannot be trusted. Analysis stays at notice level, and per-lot analysis is a next step that needs the XML.
- **Revisit if:** The notice-level numbers turn out too coarse to answer the SME and bids questions in the README.

## 2026-12-02: Raw load design

- **Decision:** Extract month by month and country by country using the API's iteration mode. Upsert into `raw.ted_award_notices` keyed on publication number. Log every window in `raw.ingestion_log` (notices TED reports vs notices stored).
- **Why:** Upserts make reruns safe. Monthly windows keep each run small and restartable. The log gives a completeness check without extra tooling.

## 2026-12-03: Staging design

- **Decision:** Three staging views: `stg_ted__notices` (one row per notice), `stg_ted__notice_cpv` (notice and CPV code) and `stg_ted__notice_submissions` (notice, type code and tender count).
- **Why:** Each has a different grain, and the CPV and submission lists would multiply rows if joined into the notice table.
- **Rule: nothing is guessed.** A value that cannot be read becomes NULL, and `total_value_json_type` records what the raw JSON actually was, so a NULL can be explained.
- **Rule: missing is not false.** `has_sme_winner` and `has_large_winner` are NULL when TED gave no winner size, not false. Analysts must compute SME share only over notices with size information.
- **Buyer country:** see "First dbt build" below. `buyer_country` is the single listed country, or `MULTI` for joint purchases.
- **Tender counts:** type codes and counts are paired by position, but only when both lists have the same length. See "First dbt build" below.
- **Definition:** "Number of bids" is the count with type code `tenders`. Many notices report other codes only, so coverage must be stated wherever the measure is used.
- **Personal data:** Staging keeps only a count of distinct winner names, not the names. A winner can be a natural person in rare cases ([TED legal notice](https://ted.europa.eu/legal-notice)), so names will only enter the marts after a deliberate decision.
- **dbt connection:** `dbt/profiles.yml` is committed and reads credentials from environment variables, so it holds no secrets and CI can use it later. `scripts/load-env.ps1` fills the variables from `.env`.

## 2026-12-03: First dbt build

The first `dbt build` ran 3 models and 22 tests: 18 passed, 3 warned, 1 failed. The tests found real data issues.

- **Joint purchases (82 notices).** The first listed buyer country was outside Germany, France and Austria. The largest group is 39 notices that all list the same 39 countries. My first rule, "first listed country is the buyer country", would count a Europe-wide purchase as one country's spending.
  - **Decision:** `buyer_country` is the country if the notice lists exactly one, otherwise `MULTI`. The full list stays in `buyer_countries`, and the first listed country stays in `first_buyer_country_listed` for reference.
  - **Why:** Country spend should not be inflated by contracts shared by many countries. Joint purchases are reported separately.
  - **Alternative:** Attribute a joint notice to whichever of the three countries it lists. It keeps more rows in country figures but hides a judgment call inside the numbers.
- **Negative total values (177 notices, test failed).** TED documents -1 as the placeholder for unpublished values.
  - **Decision:** A negative `total_value` becomes NULL (unknown). The original number stays in `total_value_raw`.
  - **Why:** A contract value cannot be negative, and summing -1 placeholders would distort spend. Nothing is lost, because the raw value is kept.
  - **Confirmed:** 173 of the 177 negative values are exactly -1. The other 4 are large negatives (about -0.6 to -3.2 million) that look like sign mistakes in the source. They are not corrected, only set to unknown, because guessing the sign would invent data.
- **Type codes and counts of different length (569 notices, warning).** The new status column shows the split across all 97,502 notices: 94,075 aligned, 2,858 report no counts, 564 have counts but no type codes at all, and only 5 have a real length mismatch (one count more than codes, so it is impossible to tell which code each count belongs to).
  - **Decision:** Counts are paired with codes only when both lists have the same length. Otherwise the count stays NULL and `lists_match` is false. Every notice gets a `submission_lists_status` (aligned, counts_without_codes, codes_without_counts, length_mismatch, none), so the gap is visible instead of hidden.
  - **Why:** A wrong pairing would put a count under the wrong code and silently distort the bids measure. A missing value is safer than a mislabeled one.
  - **Consequence:** "Number of bids" (type code `tenders`) has lower coverage than the 93% of notices that have any count. The real coverage has to be measured and stated in the README.
  - **Still unproven:** Even when the lengths match, position pairing is plausible but not verified. Check a few notices against the notice XML on TED.
- **Unreadable tender counts (2,323 counts, warning).** I first blamed mismatched lists. That was wrong: the new warning, which only looks at matching lists, still found 2,322. Looking at the actual values showed two causes:
  - **Whole numbers written with a decimal point** (`1.0`, `2.0`, `3.0`, ...). My first parser only accepted digits, so it rejected good counts. **Decision:** accept `3.0` as 3. Anything else with decimals (for example `2.5`) stays unknown.
  - **`-1` (5,167 values across all notices).** Same placeholder as for total values. **Decision:** it becomes NULL, and `submission_count_raw` keeps the original text. The warning ignores `-1` so it only fires for genuine surprises.
  - **Coverage after the fix:** 63,881 of 97,502 notices (65.5%) have a usable `tenders` count (63,772 before the fix, because the decimal bug mostly hit other type codes). About 3,400 notices have no counts or no way to pair them, and about 30,000 aligned notices report only other codes (such as `t-esubm`) or the -1 placeholder. Two counts are genuinely bad source data (`-2` and `0.3`) and stay as warnings.

## 2026-12-04: Findings from the pre-build checks

- **Republished notices.** 51 notice-identifiers appear under two publication numbers. **Decision:** keep the latest publication (latest publication date, higher publication number as tie-break) in the marts. Staging keeps all versions and will flag the latest one. **Why:** TED says republished notices keep the notice id and get a new publication id, so counting both would double-count. In 3 pairs the value changed, so the later version is the more current one.
- **Value measure.** `total-value` is the only value measure. **Why:** `result-value-notice` never fills a notice that lacks `total-value`, and `result-value-lot` is filled for only 18.8% of notices, so neither adds coverage. About 20% of notices have no value.
- **Currency.** `total_value_eur` is filled only when every listed currency is EUR. About 40 notices are excluded. Staging must stop reading only the first listed currency.
- **Contract nature.** Staging must stop reading only the first listed nature. **Decision:** `MIXED` when a notice lists more than one distinct nature (1,252 notices, 1.3%).
- **Procedure type.** 8 codes plus 996 notices with none (`UNKNOWN`).

## 2026-12-04: Marts build

- **Decision:** The data model was approved as proposed, with name plus country as the buyer key (default).
- **Built:** five seeds (country, CPV division, procedure type, contract nature, submission type), `dim_date`, `dim_buyer` and five dimensions on top of the seeds, `fct_award_notices`, `fct_tender_counts` and `bridge_notice_cpv`. Staging now flags the latest version of each notice, reads contract nature and currency as distinct values (MIXED and MULTI), and carries `notice_identifier`.
- **Reference data.** CPV division names come from the official CPV 2008 guide (Annex 1). Procedure and submission type labels come from TED's eForms code lists. Seeds force text columns so the division `03` does not become the number 3.
- **Tests as SQL, not generic tests.** Foreign-key checks are singular tests in `dbt/tests/`, so they work the same on every dbt version.
- **Checked here only on synthetic notices,** not on real data. The first real `dbt build` is the real test.

## 2026-12-04: Placeholder values in total value

- **Finding:** The first real `dbt build` passed (PASS=76, WARN=2, ERROR=0). The warning for values of exactly 1 or 1234 fired on 2,777 notices. Looking at the most repeated values showed more: of 77,406 notices with a euro value, 4,521 report 0, 2,828 report 0.01, and 2,766 report 1. In total 10,455 values are below 100 euros, about 13.5% of the notices with a value. They come from many large public buyers (for example universities, health insurers and a federal bank), mostly in Germany, so this looks like a habit in how buyers fill in unknown values, not a few typing errors. I cannot prove that, so the reported values are kept.
- **Decision:** `fct_award_notices` keeps `total_value_eur` as reported. It adds `total_value_quality` (`missing`, `not_eur`, `placeholder_like`, `ok`) and `total_value_eur_clean`, which is filled only for `ok` rows. A value is `placeholder_like` when it is below 100 euros (the `min_plausible_value_eur` variable in `dbt_project.yml`) or exactly 1234. **Spend figures use `total_value_eur_clean` and state how many notices they cover.**
- **Why:** Summing or averaging the raw values would silently include about 10,000 non-prices. Dropping them from the table would hide the problem, so the flag keeps both views.
- **Alternative:** Set the placeholder values to NULL in staging. Simpler, but it loses the information that the buyer did report something.
- **Changed test:** The noisy warning (it fired on every run) was replaced by `assert_value_quality_flag_consistent`, which checks that the flag and the clean value agree.

## 2026-12-04: Extreme values in total value

- **Finding:** After the quality flag, value quality across the 97,451 notices was: ok 66,941 (68.7%), missing 20,001 (20.5%), placeholder-like 10,465 (10.7%), not in EUR 44. The 61 notices of one billion euros or more add up to about 286 billion euros, almost half of the clean spend of about 591 billion. Several look like errors: 33.3 billion for a small school company (works), 4.2 billion for the commune of Tignes, and 2,147,483,647, which is the largest 32-bit integer. Others look plausible as framework ceilings (Deutsche Bahn 7.1 billion, Caisse des Dépôts 2.4 billion).
- **Decision:** Values at or above `max_plausible_value_eur` (one billion euros, set in `dbt_project.yml`) are flagged `extreme` and left out of `total_value_eur_clean`. They stay in `total_value_eur`. **Why:** a handful of notices would otherwise decide every spend total and ranking. **This threshold is a judgement call,** not something the data proves, so analyses should say it and can change the variable.
- **Alternative:** Keep them in and report medians only. Medians are robust, so the analysis queries will use medians and percentiles next to totals anyway.

## 2026-12-04: SME flag bug and the 999 tender count

- **Finding (SME).** The first SME analysis disagreed with itself: 79% of German notices had an SME winner but only 17% of French ones, while the tender-based measure gave 75% and 56%. The cause was my flag. TED's winner size list has a fifth code, `sme`, which means micro, small or medium combined ([TED economic-operator-size code list](https://docs.ted.europa.eu/eforms/latest/reference/code-lists/economic-operator-size.html)). `has_sme_winner` only looked for micro, small and medium, so it treated `sme` as not SME. France uses `sme` most (8,896 notices). Nobody had listed the code in the data checks, because the earlier checks only looked at fill rates, not at the values.
- **Fix.** `has_sme_winner` is now true when the winner sizes contain micro, small, medium or sme. The earlier SME results (Q3a to Q3c) are void and must be rerun.
- **Lesson.** Check the distinct values of every code field before building a flag on it. The staging tests did not catch this, because the flag was valid SQL on valid data. It was the meaning that was wrong.
- **Finding (999).** 58 tender-count entries equal exactly 999, reported by at least ten different buyers, mostly German municipal and utility buyers (AOK Bayern, Landratsamt Ortenaukreis, WBC, among others). Two more values stand out (1,164 for one forestry body, 4,576 for one French mixed-economy company), but each comes from one buyer, so only 999 is treated as a placeholder.
- **Decision.** `fct_tender_counts` keeps the count and adds `is_placeholder_like_count` (true for 999). The bid statistics in `analysis/01_readme_questions.sql` leave these out. Medians barely move, but the mean does.
- **Energy sector jump.** Energy notices (CPV 09) were up 83% in the second half. It is not one buyer: the biggest single buyer explains 52 of the 565 extra notices. Monthly counts rise from spring to a peak in November. One year of data cannot separate a real trend from a seasonal pattern.

## 2026-12-04: Pairing of tender counts checked against the XML

- **Check.** I compared the API's `received-submissions-type-code` and `-val` lists with the notice XML for two real notices. 93-2025 has one lot and four counts (tenders 5, t-esubm 5, part-req 10, t-sme 1). 100995-2025 has two lots: lot 1 reports tenders 0, lot 2 reports tenders 2, t-sme 1, t-oth-eea 0, t-no-eea 0 and t-esubm 2.
- **Result.** In both notices the API returns the counts in XML document order, lot by lot, and the code at each position matches the count at the same position. The position-pairing rule is confirmed on these two notices. TED's XML was downloaded by hand, because the site blocks automated access.
- **What it does not show.** It is two notices. A notice with more lots, or one where TED drops a lot's entries, could still differ. The rule that pairs only when both lists have the same length stays.
- **Side findings.** A lot with no tender received shows a count of 0, so zero counts are in the bid statistics (not yet measured). The same notice has no total value, but the winning tender of 309,000 euros is in the XML, so lot-level values could recover some of the 20% of notices without a value.

## 2026-12-04: Containerizing ingestion and dbt

- **Decision:** One Python 3.13 image (`docker/app/Dockerfile`) serves two on-demand compose services: `ingest` (the loader) and `dbt` (`dbt build` by default). Postgres stays the only service that `docker compose up` starts. The jobs run with `docker compose run --rm ingest` and `docker compose run --rm dbt`, and wait until Postgres reports healthy.
- **Why one image:** both tools need the same pinned dependencies, so there is one thing to build and keep current.
- **Why the project is mounted, not copied, into the container:** edits to SQL or Python take effect without rebuilding the image, and `dbt/target` and the logs stay on the host. The cost is that the image alone is not a deployable artifact. For this portfolio project, a reproducible dev environment matters more than that.
- **Why `profiles: ["tools"]`:** a plain `docker compose up -d` should not start a ten-minute load by accident.
- **Dependencies pinned** in `requirements.txt` (requests 2.34.2, psycopg 3.3.9, python-dotenv 1.2.4, dbt-core 1.12.8, dbt-postgres 1.11.0), the versions that passed the full build, so a rebuild next year gives the same behavior.
- **Secrets:** `.env` is excluded from the image by `.dockerignore`. Credentials reach the containers as environment variables at run time.
- **Verified on the user's machine (2026-12-04).** The image builds, `dbt debug` connects to the database, the loader's Austria January test printed `[OK]` (567 of 567), and the full `dbt build` inside the container finished with PASS=79, WARN=1, ERROR=0, the same as the local run.
- **git added to the image.** `dbt debug` reported `git [ERROR]` because the slim Python image has no git. The project uses no git-based dbt packages, so the build was never affected, but `dbt debug` should end green for a clean check in CI.
- **Known limit:** on Linux the containers create `dbt/target` as root, which can need a `chown` afterwards. Docker Desktop on Windows is not affected.

## 2026-12-04: Continuous integration with GitHub Actions

- **Decision:** One workflow (`.github/workflows/ci.yml`) runs on every push to `main`, every pull request, and by hand. On a clean runner it starts Postgres, builds the image, runs `dbt debug`, loads a one-month sample (January 2025, Germany, France, Austria) from the live TED API, runs `dbt build`, and removes the containers.
- **Why the same Docker Compose setup as local:** CI then tests the commands in the README. A workflow with its own setup could pass while the README instructions are broken.
- **Why one month, loaded live:** a full year takes about 10 minutes to load, which is too slow for every push. A live load also checks that the API and the loader still work. The cost is that a TED outage can fail a run for reasons unrelated to the code.
- **Why the credentials are written in the file:** the database exists only during the run and is deleted afterwards, so there is nothing to protect.
- **Result:** the first run passed in 3 minutes 37 seconds (commit 0abf0e2). The tests tuned on the full year also hold on a one-month sample.
- **Not covered:** the CI sample has no row-count or value checks against the full-year results. It proves the pipeline builds and its tests pass, not that the figures are the same as in the full run.

## 2026-12-05: Release 1.0

- **Licence: MIT.** It is short, common in portfolio and open-source data projects, and lets anyone reuse the code with credit. It covers the code only. The TED data stays under TED's own terms, which the README links.
- **One chart in the README:** reported contract value by buyer country, with each country's coverage printed beside its bar. A chart without the coverage would suggest Germany awards far less than France, which the data cannot show. The numbers are copied by hand from `analysis/01_readme_questions.sql`, and the script that draws the chart says so.
- **Version 1.0 tag:** the pipeline runs end to end on the full year, the tests pass in a container and in CI, and every known limit is written in the README.
