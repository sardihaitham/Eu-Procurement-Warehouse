-- Grain: one row per distinct award notice, latest published version only.
-- Republished versions are excluded (see is_latest_version in staging).

with notices as (

    select *
    from {{ ref('stg_ted__notices') }}
    where is_latest_version

)

select
    notices.publication_number,
    notices.notice_identifier,
    {{ date_key('notices.publication_date') }}   as publication_date_key,
    {{ buyer_key('notices.buyer_name', 'notices.buyer_country') }} as buyer_key,
    notices.buyer_country                         as buyer_country_key,
    cpv.cpv_division_key,
    coalesce(notices.procedure_type, 'UNKNOWN')   as procedure_type_key,
    coalesce(notices.contract_nature, 'UNKNOWN')  as contract_nature_key,
    -- Only summed in euros. A notice that lists other or several currencies gets NULL here.
    case when notices.total_value_currency = 'EUR' then notices.total_value end as total_value_eur,
    notices.total_value_currency,
    notices.distinct_winner_count,
    notices.has_sme_winner,
    notices.has_large_winner,
    notices.has_multiple_buyer_countries          as is_joint_purchase
from notices
join {{ ref('int_notice_main_cpv_division') }} as cpv using (publication_number)
