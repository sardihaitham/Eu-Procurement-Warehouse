-- One row per notice and CPV division (latest notice versions only).
-- A notice can cover several sectors. Count notices per sector with this table,
-- and do not split contract values across sectors.

select distinct
    cpv.publication_number,
    cpv.cpv_division as cpv_division_key
from {{ ref('stg_ted__notice_cpv') }} as cpv
join {{ ref('stg_ted__notices') }} as notices using (publication_number)
where notices.is_latest_version
