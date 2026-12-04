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
    -- Quality of the reported value. About 13% of the notices that have a value report 0, 0.01 or 1,
    -- which are placeholders, not real prices (see docs/decision-log.md, 2026-12-04).
    -- 1234 was also seen repeatedly and looks like a dummy entry.
    -- At the other end, values of one billion euros or more are flagged extreme (for example 33 billion for a
    -- small school, and 2147483647, the 32-bit integer maximum). Some may be real framework ceilings.
    -- The reported value stays in total_value_eur. Use total_value_eur_clean for spend.
    case
        when notices.total_value is null then 'missing'
        when notices.total_value_currency is distinct from 'EUR' then 'not_eur'
        when notices.total_value < {{ var('min_plausible_value_eur') }} or notices.total_value = 1234 then 'placeholder_like'
        when notices.total_value >= {{ var('max_plausible_value_eur') }} then 'extreme'
        else 'ok'
    end as total_value_quality,
    case
        when notices.total_value_currency = 'EUR'
         and notices.total_value >= {{ var('min_plausible_value_eur') }}
         and notices.total_value <> 1234
         and notices.total_value < {{ var('max_plausible_value_eur') }}
        then notices.total_value
    end as total_value_eur_clean,
    notices.distinct_winner_count,
    notices.has_sme_winner,
    notices.has_large_winner,
    notices.has_multiple_buyer_countries          as is_joint_purchase
from notices
join {{ ref('int_notice_main_cpv_division') }} as cpv using (publication_number)
