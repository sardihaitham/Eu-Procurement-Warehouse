{{ config(severity='warn') }}

-- Warns if a notice has a different number of type codes and counts.
-- stg_ted__notice_submissions pairs the two lists by position, which only works
-- if they have the same length.
select
    publication_number,
    jsonb_array_length({{ jsonb_as_array("payload -> 'received-submissions-type-code'") }}) as code_count,
    jsonb_array_length({{ jsonb_as_array("payload -> 'received-submissions-type-val'") }})  as value_count
from {{ source('raw', 'ted_award_notices') }}
where jsonb_array_length({{ jsonb_as_array("payload -> 'received-submissions-type-code'") }})
   <> jsonb_array_length({{ jsonb_as_array("payload -> 'received-submissions-type-val'") }})
