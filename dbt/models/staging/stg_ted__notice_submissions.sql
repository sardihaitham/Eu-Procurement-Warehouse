-- One row per reported tender type code: notice, position in the list, type code and count.
--
-- TED sends two parallel lists per notice: the type of each count
-- (tenders, t-esubm, t-sme, ...) and the count itself. We pair them by position,
-- but ONLY when both lists have the same length. For the others there is no way to
-- tell which count belongs to which code, so the count stays NULL and lists_match is false.
--
-- Notices that have counts but no codes at all produce no rows here. They are
-- visible in stg_ted__notices.submission_lists_status ('counts_without_codes').
--
-- "Number of bids" is the count where submission_type_code = 'tenders' and lists_match.
-- Many notices do not report it.

with source as (

    select
        publication_number,
        {{ jsonb_as_array("payload -> 'received-submissions-type-code'") }} as code_list,
        {{ jsonb_as_array("payload -> 'received-submissions-type-val'") }}  as val_list
    from {{ source('raw', 'ted_award_notices') }}

),

lengths as (

    select
        publication_number,
        code_list,
        val_list,
        jsonb_array_length(code_list) = jsonb_array_length(val_list) as lists_match
    from source

),

codes as (

    select
        lengths.publication_number,
        lengths.lists_match,
        c.list_position::int as list_position,
        c.code
    from lengths
    cross join lateral jsonb_array_elements_text(lengths.code_list) with ordinality as c(code, list_position)

),

vals as (

    select
        lengths.publication_number,
        v.list_position::int as list_position,
        v.val
    from lengths
    cross join lateral jsonb_array_elements_text(lengths.val_list) with ordinality as v(val, list_position)

)

select
    codes.publication_number,
    codes.list_position,
    codes.code as submission_type_code,
    codes.lists_match,
    vals.val as submission_count_raw,
    -- Only trusted when the lists match. TED writes some whole numbers with a decimal
    -- point ("3.0"), which are fine. Anything else, such as the -1 placeholder, becomes NULL.
    case
        when codes.lists_match and vals.val ~ '^[0-9]+(\.0+)?$' then (vals.val::numeric)::bigint
    end as submission_count
from codes
left join vals
    on vals.publication_number = codes.publication_number
    and vals.list_position = codes.list_position
