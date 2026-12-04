-- Phase 4: the four README questions, answered from the marts. Read-only.
-- Run from the project root (see docs/analysis.md). Every result shows its coverage.
-- Value figures use total_value_eur_clean (see docs/decision-log.md, 2026-12-04).

\echo '=============================================================='
\echo 'Q1a. Which countries award the most contract value?'
\echo '     Coverage differs by country, so read total, median and coverage together.'
\echo '=============================================================='
SELECT buyer_country_key AS country,
       count(*)                                                        AS notices,
       count(total_value_eur_clean)                                    AS with_clean_value,
       round(100.0 * count(total_value_eur_clean) / count(*), 1)       AS coverage_pct,
       round(sum(total_value_eur_clean) / 1e9, 1)                      AS total_billions_eur,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY total_value_eur_clean)::numeric) AS median_eur
FROM marts.fct_award_notices
GROUP BY 1 ORDER BY 5 DESC NULLS LAST;

\echo '== Q1b. Top 15 buyers by clean value (buyers with at least 5 valued notices)'
SELECT b.buyer_name, f.buyer_country_key AS country,
       count(*)                                         AS notices,
       count(f.total_value_eur_clean)                   AS with_clean_value,
       round(sum(f.total_value_eur_clean) / 1e6)        AS total_millions_eur,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY f.total_value_eur_clean)::numeric) AS median_eur
FROM marts.fct_award_notices f
JOIN marts.dim_buyer b USING (buyer_key)
GROUP BY 1, 2
HAVING count(f.total_value_eur_clean) >= 5
ORDER BY sum(f.total_value_eur_clean) DESC NULLS LAST
LIMIT 15;

\echo '== Q1c. Top 15 buyers by number of notices (not affected by missing values)'
SELECT b.buyer_name, f.buyer_country_key AS country, count(*) AS notices,
       round(100.0 * count(f.total_value_eur_clean) / count(*), 0) AS value_coverage_pct
FROM marts.fct_award_notices f
JOIN marts.dim_buyer b USING (buyer_key)
GROUP BY 1, 2 ORDER BY 3 DESC LIMIT 15;

\echo '=============================================================='
\echo 'Q2. Which sectors (CPV divisions) are growing or shrinking?'
\echo '    Notices published in the second half of 2025 compared with the first half.'
\echo '    Counts notices that touch a sector (a notice can touch several). Divisions with 1,000+ notices.'
\echo '=============================================================='
WITH halves AS (
  SELECT br.cpv_division_key,
         count(*) FILTER (WHERE d.month <= 6) AS h1_notices,
         count(*) FILTER (WHERE d.month >= 7) AS h2_notices
  FROM marts.bridge_notice_cpv br
  JOIN marts.fct_award_notices f USING (publication_number)
  JOIN marts.dim_date d ON d.date_key = f.publication_date_key
  GROUP BY 1)
SELECT h.cpv_division_key AS division, c.cpv_division_name AS sector,
       h.h1_notices, h.h2_notices,
       round(100.0 * (h.h2_notices - h.h1_notices) / nullif(h.h1_notices, 0), 1) AS change_pct
FROM halves h
JOIN marts.dim_cpv_division c USING (cpv_division_key)
WHERE h.h1_notices + h.h2_notices >= 1000
ORDER BY change_pct DESC NULLS LAST;

\echo '== Q2b. Total notices per month (to see whether the whole market moved, not just a sector)'
SELECT d.month, d.month_name, count(*) AS notices
FROM marts.fct_award_notices f
JOIN marts.dim_date d ON d.date_key = f.publication_date_key
GROUP BY 1, 2 ORDER BY 1;

\echo '=============================================================='
\echo 'Q3a. What share of contracts is won by SMEs? Winner-based.'
\echo '     Only notices where TED reported a winner size. Share of those with at least one SME winner.'
\echo '=============================================================='
SELECT buyer_country_key AS country,
       count(*)                                                   AS notices,
       count(has_sme_winner)                                      AS with_winner_size,
       round(100.0 * count(has_sme_winner) / count(*), 1)         AS size_coverage_pct,
       round(100.0 * count(*) FILTER (WHERE has_sme_winner) / nullif(count(has_sme_winner), 0), 1) AS pct_with_sme_winner
FROM marts.fct_award_notices
GROUP BY 1 ORDER BY 2 DESC;

\echo '== Q3b. Same, by contract nature'
SELECT contract_nature_key AS nature,
       count(has_sme_winner) AS with_winner_size,
       round(100.0 * count(*) FILTER (WHERE has_sme_winner) / nullif(count(has_sme_winner), 0), 1) AS pct_with_sme_winner
FROM marts.fct_award_notices
GROUP BY 1 ORDER BY 2 DESC;

\echo '== Q3c. Same, by sector (single-division notices with 1,000+ size-reporting notices)'
SELECT f.cpv_division_key AS division, c.cpv_division_name AS sector,
       count(f.has_sme_winner) AS with_winner_size,
       round(100.0 * count(*) FILTER (WHERE f.has_sme_winner) / nullif(count(f.has_sme_winner), 0), 1) AS pct_with_sme_winner
FROM marts.fct_award_notices f
JOIN marts.dim_cpv_division c USING (cpv_division_key)
WHERE f.cpv_division_key NOT IN ('MIXED', 'UNKNOWN')
GROUP BY 1, 2
HAVING count(f.has_sme_winner) >= 1000
ORDER BY pct_with_sme_winner DESC;

\echo '== Q3d. SME share of tenders received (tender-based): t-sme tenders / all tenders'
\echo '     Only notices that report both counts. Compare with Q3a: they measure different things.'
WITH per_notice AS (
  SELECT t.publication_number, f.buyer_country_key,
         sum(t.tender_count) FILTER (WHERE t.submission_type_key = 'tenders') AS all_tenders,
         sum(t.tender_count) FILTER (WHERE t.submission_type_key = 't-sme')   AS sme_tenders
  FROM marts.fct_tender_counts t
  JOIN marts.fct_award_notices f USING (publication_number)
  WHERE NOT t.is_placeholder_like_count
  GROUP BY 1, 2)
SELECT buyer_country_key AS country,
       count(*)                                           AS notices_reporting_both,
       sum(all_tenders)                                   AS all_tenders,
       sum(sme_tenders)                                   AS sme_tenders,
       round(100.0 * sum(sme_tenders) / nullif(sum(all_tenders), 0), 1) AS sme_share_of_tenders_pct
FROM per_notice
WHERE all_tenders IS NOT NULL AND sme_tenders IS NOT NULL AND all_tenders > 0
GROUP BY 1 ORDER BY 2 DESC;

\echo '=============================================================='
\echo 'Q4a. How many bids does a typical tender get? (type code "tenders" only, the 999 placeholder left out)'
\echo '     One row per reported entry, roughly one per lot result. Coverage: notices with a usable count.'
\echo '=============================================================='
WITH bids AS (
  SELECT t.publication_number, t.tender_count, f.buyer_country_key, f.procedure_type_key, f.contract_nature_key
  FROM marts.fct_tender_counts t
  JOIN marts.fct_award_notices f USING (publication_number)
  WHERE t.submission_type_key = 'tenders' AND NOT t.is_placeholder_like_count),
cov AS (SELECT buyer_country_key, count(*) AS notices FROM marts.fct_award_notices GROUP BY 1)
SELECT b.buyer_country_key AS country,
       count(*)                                         AS entries,
       count(DISTINCT b.publication_number)             AS notices,
       round(100.0 * count(DISTINCT b.publication_number) / max(cov.notices), 1) AS notice_coverage_pct,
       percentile_cont(0.5) WITHIN GROUP (ORDER BY b.tender_count) AS median_bids,
       round(avg(b.tender_count), 2)                    AS mean_bids,
       round(100.0 * count(*) FILTER (WHERE b.tender_count = 1) / count(*), 1) AS pct_single_bid,
       round(100.0 * count(*) FILTER (WHERE b.tender_count >= 5) / count(*), 1) AS pct_5_or_more
FROM bids b JOIN cov USING (buyer_country_key)
GROUP BY 1 ORDER BY 2 DESC;

\echo '== Q4b. Bids by procedure type'
WITH bids AS (
  SELECT t.tender_count, f.procedure_type_key
  FROM marts.fct_tender_counts t
  JOIN marts.fct_award_notices f USING (publication_number)
  WHERE t.submission_type_key = 'tenders' AND NOT t.is_placeholder_like_count)
SELECT p.procedure_type_key AS procedure, count(*) AS entries,
       percentile_cont(0.5) WITHIN GROUP (ORDER BY tender_count) AS median_bids,
       round(avg(tender_count), 2) AS mean_bids,
       round(100.0 * count(*) FILTER (WHERE tender_count = 1) / count(*), 1) AS pct_single_bid
FROM bids JOIN marts.dim_procedure_type p ON p.procedure_type_key = bids.procedure_type_key
GROUP BY 1 HAVING count(*) >= 100 ORDER BY 2 DESC;

\echo '== Q4c. Bids by contract nature'
WITH bids AS (
  SELECT t.tender_count, f.contract_nature_key
  FROM marts.fct_tender_counts t
  JOIN marts.fct_award_notices f USING (publication_number)
  WHERE t.submission_type_key = 'tenders' AND NOT t.is_placeholder_like_count)
SELECT contract_nature_key AS nature, count(*) AS entries,
       percentile_cont(0.5) WITHIN GROUP (ORDER BY tender_count) AS median_bids,
       round(avg(tender_count), 2) AS mean_bids,
       round(100.0 * count(*) FILTER (WHERE tender_count = 1) / count(*), 1) AS pct_single_bid
FROM bids GROUP BY 1 ORDER BY 2 DESC;

\echo '== Q4d. Largest bid counts (to see whether a few outliers pull the mean up)'
SELECT t.tender_count, count(*) AS entries
FROM marts.fct_tender_counts t
WHERE t.submission_type_key = 'tenders' AND t.tender_count >= 50
GROUP BY 1 ORDER BY 1 DESC LIMIT 10;
