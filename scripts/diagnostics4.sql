-- Phase 3 pre-build checks. Read-only. Run after reloading the full year.
\echo '== 1. rows in raw, and how many have notice-identifier'
SELECT count(*) AS notices,
       count(payload->'notice-identifier') AS with_notice_identifier,
       count(DISTINCT payload->>'notice-identifier') AS distinct_notice_identifiers
FROM raw.ted_award_notices;

\echo '== 2. notice-identifier values shared by more than one publication number'
SELECT count(*) AS shared_identifiers, coalesce(sum(n),0) AS notices_involved
FROM (SELECT payload->>'notice-identifier' AS id, count(*) AS n
      FROM raw.ted_award_notices
      WHERE payload->>'notice-identifier' IS NOT NULL
      GROUP BY 1 HAVING count(*) > 1) s;

\echo '== 3. fill rates (field present and not an empty list)'
WITH f AS (
  SELECT k AS field, count(*) FILTER (
           WHERE payload->k IS NOT NULL
             AND payload->k NOT IN ('null'::jsonb, '[]'::jsonb, '""'::jsonb, '{}'::jsonb)) AS filled,
         count(*) AS total
  FROM raw.ted_award_notices,
       unnest(ARRAY['total-value','result-value-notice','result-value-lot',
                    'buyer-identifier','procedure-type','contract-nature']) AS k
  GROUP BY k)
SELECT field, filled, total, round(100.0*filled/total,1) AS pct FROM f ORDER BY field;

\echo '== 4. currency of total-value'
SELECT payload->'total-value-cur' AS currency, count(*) AS notices
FROM raw.ted_award_notices
GROUP BY 1 ORDER BY 2 DESC LIMIT 10;

\echo '== 5. procedure-type values'
SELECT payload->'procedure-type' AS procedure_type, count(*) AS notices
FROM raw.ted_award_notices
GROUP BY 1 ORDER BY 2 DESC LIMIT 15;

\echo '== 6. contract-nature values'
SELECT payload->'contract-nature' AS contract_nature, count(*) AS notices
FROM raw.ted_award_notices
GROUP BY 1 ORDER BY 2 DESC LIMIT 10;
