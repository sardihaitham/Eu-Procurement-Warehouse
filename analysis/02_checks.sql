-- Follow-up checks on surprising results from 01_readme_questions.sql. Read-only.
\echo '== 1. winner size codes by country (latest notice versions; one row per notice and code)'
SELECT buyer_country, size_code, count(*) AS notices
FROM staging.stg_ted__notices n
CROSS JOIN LATERAL unnest(n.winner_sizes) AS s(size_code)
WHERE n.is_latest_version
GROUP BY 1, 2 ORDER BY 1, 3 DESC;

\echo '== 2. notices with a winner size but has_sme_winner = false: which code combinations?'
SELECT buyer_country, winner_sizes, count(*) AS notices
FROM staging.stg_ted__notices
WHERE is_latest_version AND winner_sizes IS NOT NULL AND has_sme_winner = false
GROUP BY 1, 2 ORDER BY 3 DESC LIMIT 12;

\echo '== 3. winner-size JSON shape in the raw data, by country'
SELECT n.buyer_country, jsonb_typeof(r.payload -> 'winner-size') AS json_type, count(*) AS notices
FROM raw.ted_award_notices r
JOIN staging.stg_ted__notices n USING (publication_number)
WHERE n.is_latest_version
GROUP BY 1, 2 ORDER BY 1, 3 DESC;

\echo '== 4. who reports tender counts of 999 or more?'
SELECT b.buyer_name, f.buyer_country_key AS country, t.tender_count, count(*) AS entries
FROM marts.fct_tender_counts t
JOIN marts.fct_award_notices f USING (publication_number)
JOIN marts.dim_buyer b ON b.buyer_key = f.buyer_key
WHERE t.submission_type_key = 'tenders' AND t.tender_count >= 999
GROUP BY 1, 2, 3 ORDER BY 4 DESC LIMIT 12;

\echo '== 5. what drives the jump in energy notices (CPV 09), first half versus second half?'
SELECT b.buyer_name, f.buyer_country_key AS country,
       count(*) FILTER (WHERE d.month <= 6) AS h1_notices,
       count(*) FILTER (WHERE d.month >= 7) AS h2_notices
FROM marts.bridge_notice_cpv br
JOIN marts.fct_award_notices f USING (publication_number)
JOIN marts.dim_date d ON d.date_key = f.publication_date_key
JOIN marts.dim_buyer b ON b.buyer_key = f.buyer_key
WHERE br.cpv_division_key = '09'
GROUP BY 1, 2
ORDER BY count(*) FILTER (WHERE d.month >= 7) DESC LIMIT 10;

\echo '== 6. energy notices (CPV 09) per month'
SELECT d.month, count(*) AS notices
FROM marts.bridge_notice_cpv br
JOIN marts.fct_award_notices f USING (publication_number)
JOIN marts.dim_date d ON d.date_key = f.publication_date_key
WHERE br.cpv_division_key = '09'
GROUP BY 1 ORDER BY 1;
