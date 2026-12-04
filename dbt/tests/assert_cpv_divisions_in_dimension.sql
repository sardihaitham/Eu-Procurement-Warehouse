{{ config(severity='warn') }}

-- Warns about CPV divisions in the data that the official division list does not contain
-- (for example a code from the supplementary vocabulary). Facts would then have no matching dimension row.
select 'fct_award_notices' as table_name, f.cpv_division_key, count(*) as rows_affected
from {{ ref('fct_award_notices') }} f
left join {{ ref('dim_cpv_division') }} d on d.cpv_division_key = f.cpv_division_key
where d.cpv_division_key is null
group by f.cpv_division_key
union all
select 'bridge_notice_cpv', b.cpv_division_key, count(*)
from {{ ref('bridge_notice_cpv') }} b
left join {{ ref('dim_cpv_division') }} d on d.cpv_division_key = b.cpv_division_key
where d.cpv_division_key is null
group by b.cpv_division_key
union all
select 'fct_tender_counts', t.cpv_division_key, count(*)
from {{ ref('fct_tender_counts') }} t
left join {{ ref('dim_cpv_division') }} d on d.cpv_division_key = t.cpv_division_key
where d.cpv_division_key is null
group by t.cpv_division_key
