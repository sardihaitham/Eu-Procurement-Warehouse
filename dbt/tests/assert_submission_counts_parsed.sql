{{ config(severity='warn') }}

-- Warns about tender counts that are neither a readable whole number nor TED's -1
-- placeholder, in notices whose code and count lists match (for example "2.5" or an empty value).
select publication_number, list_position, submission_type_code, submission_count_raw
from {{ ref('stg_ted__notice_submissions') }}
where lists_match
  and submission_count is null
  and submission_count_raw is distinct from '-1'
