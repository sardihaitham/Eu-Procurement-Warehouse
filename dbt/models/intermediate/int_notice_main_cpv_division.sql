-- One row per notice: its CPV division, MIXED if it lists several, UNKNOWN if none.
-- Notices without any CPV code have no row in stg_ted__notice_cpv, so they come from the left join.

with notices as (

    select publication_number
    from {{ ref('stg_ted__notices') }}
    where is_latest_version

),

divisions as (

    select
        publication_number,
        count(distinct cpv_division) as division_count,
        min(cpv_division) as single_division
    from {{ ref('stg_ted__notice_cpv') }}
    group by publication_number

)

select
    notices.publication_number,
    case
        when divisions.division_count = 1 then divisions.single_division
        when divisions.division_count > 1 then 'MIXED'
        else 'UNKNOWN'
    end as cpv_division_key
from notices
left join divisions using (publication_number)
