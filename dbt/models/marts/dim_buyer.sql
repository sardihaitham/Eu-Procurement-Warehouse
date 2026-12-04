-- One row per buyer, identified by normalised name plus country (Type 1: no history kept).
-- The display name is the spelling used most often for that key.

with named as (

    select
        {{ buyer_key('buyer_name', 'buyer_country') }} as buyer_key,
        buyer_country,
        coalesce(nullif(trim(buyer_name), ''), '(unknown buyer)') as display_name
    from {{ ref('stg_ted__notices') }}
    where is_latest_version

),

counted as (

    select buyer_key, buyer_country, display_name, count(*) as notice_count
    from named
    group by buyer_key, buyer_country, display_name

),

ranked as (

    select
        buyer_key,
        buyer_country,
        display_name,
        sum(notice_count) over (partition by buyer_key) as notice_count,
        row_number() over (partition by buyer_key order by notice_count desc, display_name) as name_rank
    from counted

)

select
    buyer_key,
    display_name as buyer_name,
    buyer_country as buyer_country_key,
    notice_count
from ranked
where name_rank = 1
