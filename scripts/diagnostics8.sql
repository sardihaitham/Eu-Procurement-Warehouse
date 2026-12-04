-- After the rebuild with the extreme-value flag. Read-only.
\echo '== 1. value quality overall'
SELECT total_value_quality, count(*) AS notices,
       round(100.0 * count(*) / sum(count(*)) OVER (), 1) AS pct
FROM marts.fct_award_notices GROUP BY 1 ORDER BY 2 DESC;

\echo '== 2. clean value by country: coverage, total, median, 90th percentile'
SELECT buyer_country_key,
       count(*) AS notices,
       count(total_value_eur_clean) AS with_clean_value,
       round(100.0 * count(total_value_eur_clean) / count(*), 1) AS coverage_pct,
       round(sum(total_value_eur_clean) / 1e9, 1) AS total_billions,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY total_value_eur_clean)::numeric) AS median_eur,
       round(percentile_cont(0.9) WITHIN GROUP (ORDER BY total_value_eur_clean)::numeric) AS p90_eur
FROM marts.fct_award_notices GROUP BY 1 ORDER BY 5 DESC NULLS LAST;

\echo '== 3. text encoding check: names with non-ASCII letters vs names with a question mark'
SELECT count(*) FILTER (WHERE buyer_name ~ '[^\x01-\x7f]') AS names_with_non_ascii,
       count(*) FILTER (WHERE buyer_name LIKE '%?%')       AS names_with_question_mark,
       count(*)                                            AS buyers
FROM marts.dim_buyer;
SHOW client_encoding;
SHOW server_encoding;
