-- After the rebuild. Read-only.
\echo '== 1. value quality overall'
SELECT total_value_quality, count(*) AS notices,
       round(100.0 * count(*) / sum(count(*)) OVER (), 1) AS pct
FROM marts.fct_award_notices GROUP BY 1 ORDER BY 2 DESC;

\echo '== 2. the largest reported values (EUR)'
SELECT f.publication_number, b.buyer_name, f.buyer_country_key, f.contract_nature_key, f.total_value_eur
FROM marts.fct_award_notices f JOIN marts.dim_buyer b USING (buyer_key)
WHERE f.total_value_eur IS NOT NULL
ORDER BY f.total_value_eur DESC LIMIT 15;

\echo '== 3. notices of one billion euros or more by country'
SELECT buyer_country_key, count(*) AS notices, round(sum(total_value_eur) / 1e9, 1) AS billions
FROM marts.fct_award_notices WHERE total_value_eur >= 1e9 GROUP BY 1 ORDER BY 2 DESC;

\echo '== 4. total clean spend by country, in billions of euros'
SELECT buyer_country_key, count(total_value_eur_clean) AS notices_with_clean_value,
       round(sum(total_value_eur_clean) / 1e9, 1) AS billions
FROM marts.fct_award_notices GROUP BY 1 ORDER BY 3 DESC NULLS LAST;
