-- Grain: one row per notice and trusted tender-count entry (latest notice versions only).
-- Trusted = the type-code list and the count list have the same length AND the count is a whole number.
-- Placeholders such as -1 are excluded, not turned into zero.

select
    sub.publication_number,
    sub.list_position,
    fct.publication_date_key,
    fct.buyer_key,
    fct.buyer_country_key,
    fct.cpv_division_key,
    sub.submission_type_code as submission_type_key,
    sub.submission_count     as tender_count,
    -- 999 is reported by at least ten different buyers, mostly German municipal and utility buyers, and
    -- looks like a placeholder for "many" or "unknown". Kept, but flagged so analyses can leave it out.
    sub.submission_count = 999 as is_placeholder_like_count
from {{ ref('stg_ted__notice_submissions') }} as sub
join {{ ref('fct_award_notices') }} as fct using (publication_number)
where sub.lists_match
  and sub.submission_count is not null
