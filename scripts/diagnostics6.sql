-- Placeholder-looking total values. Read-only. Run after `dbt build`.
\echo '== 1. the 2,777 notices: by value'
SELECT total_value_eur AS value, count(*) AS notices
FROM marts.fct_award_notices
WHERE total_value_eur IN (1, 1234)
GROUP BY 1 ORDER BY 1;

\echo '== 2. by buyer country and contract nature'
SELECT buyer_country_key, contract_nature_key, count(*) AS notices
FROM marts.fct_award_notices
WHERE total_value_eur IN (1, 1234)
GROUP BY 1, 2 ORDER BY 3 DESC LIMIT 12;

\echo '== 3. top 15 buyers with these values'
SELECT b.buyer_name, f.buyer_country_key, count(*) AS notices
FROM marts.fct_award_notices f
JOIN marts.dim_buyer b USING (buyer_key)
WHERE f.total_value_eur IN (1, 1234)
GROUP BY 1, 2 ORDER BY 3 DESC LIMIT 15;

\echo '== 4. most repeated total values overall (EUR notices)'
SELECT total_value_eur AS value, count(*) AS notices
FROM marts.fct_award_notices
WHERE total_value_eur IS NOT NULL
GROUP BY 1 ORDER BY 2 DESC LIMIT 20;

\echo '== 5. how many values are below 100 or above 1 billion'
SELECT count(*) FILTER (WHERE total_value_eur < 100)            AS below_100,
       count(*) FILTER (WHERE total_value_eur >= 1000000000)    AS one_billion_or_more,
       count(*) FILTER (WHERE total_value_eur IS NOT NULL)      AS with_value
FROM marts.fct_award_notices;
