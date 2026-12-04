-- Does position pairing of type codes and counts match the notice XML? Read-only.
\echo '== 1. notice 93-2025 as the API returned it (XML says: tenders 5, t-esubm 5, part-req 10, t-sme 1, in that order)'
SELECT payload -> 'received-submissions-type-code' AS codes,
       payload -> 'received-submissions-type-val'  AS vals,
       payload -> 'identifier-lot'                 AS lots
FROM raw.ted_award_notices WHERE publication_number = '93-2025';

\echo '== 2. the same notice as our model pairs it'
SELECT list_position, submission_type_code, lists_match, submission_count_raw, submission_count
FROM staging.stg_ted__notice_submissions
WHERE publication_number = '93-2025' ORDER BY list_position;

\echo '== 3. candidates for a multi-lot check: aligned lists, 2+ "tenders" entries, 3+ different counts, 4 to 6 entries'
SELECT publication_number,
       payload -> 'received-submissions-type-code' AS codes,
       payload -> 'received-submissions-type-val'  AS vals,
       payload -> 'identifier-lot'                 AS lots
FROM raw.ted_award_notices
WHERE jsonb_typeof(payload -> 'received-submissions-type-code') = 'array'
  AND jsonb_array_length(payload -> 'received-submissions-type-code') BETWEEN 4 AND 6
  AND jsonb_array_length(payload -> 'received-submissions-type-code') = jsonb_array_length(payload -> 'received-submissions-type-val')
  AND (SELECT count(*) FROM jsonb_array_elements_text(payload -> 'received-submissions-type-code') c WHERE c = 'tenders') >= 2
  AND (SELECT count(DISTINCT v) FROM jsonb_array_elements_text(payload -> 'received-submissions-type-val') v) >= 3
ORDER BY publication_number
LIMIT 6;
