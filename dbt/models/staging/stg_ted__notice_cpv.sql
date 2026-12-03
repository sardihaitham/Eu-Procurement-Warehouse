-- One row per notice and CPV (procurement category) code.
-- TED repeats the same code several times per notice, so we keep distinct pairs.

with source as (

    select
        publication_number,
        {{ jsonb_as_array("payload -> 'classification-cpv'") }} as cpv_list
    from {{ source('raw', 'ted_award_notices') }}

)

select distinct
    source.publication_number,
    c.cpv_code,
    left(c.cpv_code, 2) as cpv_division,  -- broad sector, for example 72 = IT services
    left(c.cpv_code, 3) as cpv_group
from source
cross join lateral jsonb_array_elements_text(source.cpv_list) as c(cpv_code)
