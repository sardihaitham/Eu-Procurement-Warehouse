-- Fails if a tender count is kept for a notice whose type codes and counts differ in length.
-- Those counts cannot be tied to a code, so staging must leave them NULL.
select publication_number, list_position, submission_type_code, submission_count
from {{ ref('stg_ted__notice_submissions') }}
where lists_match = false
  and submission_count is not null
