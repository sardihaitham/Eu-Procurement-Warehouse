{{ config(severity='warn') }}

-- Warns about tender counts that could not be read as a whole number even though the
-- code and count lists match (for example placeholders such as -1 or empty values).
select publication_number, list_position, submission_type_code
from {{ ref('stg_ted__notice_submissions') }}
where lists_match
  and submission_count is null
