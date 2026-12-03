-- One row per reported tender count: notice, position in the list, type code and count.
--
-- TED sends two parallel lists per notice: the type of each count
-- (tenders, t-esubm, t-sme, ...) and the count itself. We pair them by position.
-- tests/assert_submission_lists_same_length.sql warns if that assumption breaks.
--
-- A count only means something together with its code. "Number of bids" is the
-- count where submission_type_code = 'tenders', and many notices do not report it.

with source as (

    select
        publication_number,
        {{ jsonb_as_array("payload -> 'received-submissions-type-code'") }} as code_list,
        {{ jsonb_as_array("payload -> 'received-submissions-type-val'") }}  as val_list
    from {{ source('raw', 'ted_award_notices') }}

),

codes as (

    select
        source.publication_number,
        c.list_position::int as list_position,
        c.code
    from source
    cross join lateral jsonb_array_elements_text(source.code_list) with ordinality as c(code, list_position)

),

vals as (

    select
        source.publication_number,
        v.list_position::int as list_position,
        v.val
    from source
    cross join lateral jsonb_array_elements_text(source.val_list) with ordinality as v(val, list_position)

)

select
    codes.publication_number,
    codes.list_position,
    codes.code as submission_type_code,
    -- Only whole numbers count. Placeholders such as -1 become NULL.
    case when vals.val ~ '^[0-9]+$' then vals.val::int end as submission_count
from codes
left join vals
    on vals.publication_number = codes.publication_number
    and vals.list_position = codes.list_position
