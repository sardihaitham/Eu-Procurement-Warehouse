-- Phase 3 follow-up checks. Read-only.
\echo '== 1. republished notices: the 51 shared notice-identifiers (first 12 pairs)'
SELECT payload->>'notice-identifier' AS notice_identifier,
       string_agg(publication_number || ' (' || coalesce(payload->>'publication-date','?') || ')', '  |  '
                  ORDER BY publication_number) AS publications,
       string_agg(coalesce(payload->>'total-value','-'), '  |  ' ORDER BY publication_number) AS total_values
FROM raw.ted_award_notices
GROUP BY 1 HAVING count(*) > 1
ORDER BY 1 LIMIT 12;

\echo '== 2. same notice-identifier: do the publication dates differ?'
SELECT count(*) AS pairs,
       count(*) FILTER (WHERE n_dates = 1) AS same_publication_date,
       count(*) FILTER (WHERE n_dates > 1) AS different_publication_dates,
       count(*) FILTER (WHERE n_values > 1) AS different_total_values
FROM (SELECT count(DISTINCT payload->>'publication-date') AS n_dates,
             count(DISTINCT payload->>'total-value') AS n_values
      FROM raw.ted_award_notices
      GROUP BY payload->>'notice-identifier' HAVING count(*) > 1) s;

\echo '== 3. total-value versus result-value-notice'
WITH v AS (
  SELECT payload->>'total-value' AS tv, payload->>'result-value-notice' AS rv
  FROM raw.ted_award_notices)
SELECT count(*) FILTER (WHERE tv IS NOT NULL AND rv IS NOT NULL AND tv = rv)  AS both_equal,
       count(*) FILTER (WHERE tv IS NOT NULL AND rv IS NOT NULL AND tv <> rv) AS both_but_differ,
       count(*) FILTER (WHERE tv IS NULL AND rv IS NOT NULL)                  AS only_result_value,
       count(*) FILTER (WHERE tv IS NOT NULL AND rv IS NULL)                  AS only_total_value,
       count(*) FILTER (WHERE tv IS NULL AND rv IS NULL)                      AS neither
FROM v;

\echo '== 4. examples where they differ'
SELECT publication_number, payload->>'total-value' AS total_value, payload->>'result-value-notice' AS result_value_notice
FROM raw.ted_award_notices
WHERE payload->>'total-value' IS NOT NULL AND payload->>'result-value-notice' IS NOT NULL
  AND payload->>'total-value' <> payload->>'result-value-notice'
LIMIT 8;

\echo '== 5. contract-nature: how many different natures per notice'
SELECT n_natures, count(*) AS notices
FROM (SELECT publication_number,
             (SELECT count(DISTINCT e) FROM jsonb_array_elements_text(
                 CASE WHEN jsonb_typeof(payload->'contract-nature') = 'array'
                      THEN payload->'contract-nature' ELSE '[]'::jsonb END) e) AS n_natures
      FROM raw.ted_award_notices) s
GROUP BY 1 ORDER BY 1;

\echo '== 6. procedure-type: JSON type seen'
SELECT jsonb_typeof(payload->'procedure-type') AS json_type, count(*) AS notices
FROM raw.ted_award_notices GROUP BY 1 ORDER BY 2 DESC;
