-- Every key in the fact tables must exist in its dimension. Returns one row per broken relationship.
-- (CPV divisions are checked separately, as a warning, in assert_cpv_divisions_in_dimension.)
select 'fct_award_notices.publication_date_key' as relationship, count(*) as orphan_rows
from {{ ref('fct_award_notices') }} f
left join {{ ref('dim_date') }} d on d.date_key = f.publication_date_key
where d.date_key is null
having count(*) > 0
union all
select 'fct_award_notices.buyer_key', count(*)
from {{ ref('fct_award_notices') }} f
left join {{ ref('dim_buyer') }} d on d.buyer_key = f.buyer_key
where d.buyer_key is null
having count(*) > 0
union all
select 'fct_award_notices.buyer_country_key', count(*)
from {{ ref('fct_award_notices') }} f
left join {{ ref('dim_country') }} d on d.country_key = f.buyer_country_key
where d.country_key is null
having count(*) > 0
union all
select 'fct_award_notices.procedure_type_key', count(*)
from {{ ref('fct_award_notices') }} f
left join {{ ref('dim_procedure_type') }} d on d.procedure_type_key = f.procedure_type_key
where d.procedure_type_key is null
having count(*) > 0
union all
select 'fct_award_notices.contract_nature_key', count(*)
from {{ ref('fct_award_notices') }} f
left join {{ ref('dim_contract_nature') }} d on d.contract_nature_key = f.contract_nature_key
where d.contract_nature_key is null
having count(*) > 0
union all
select 'fct_tender_counts.submission_type_key', count(*)
from {{ ref('fct_tender_counts') }} f
left join {{ ref('dim_submission_type') }} d on d.submission_type_key = f.submission_type_key
where d.submission_type_key is null
having count(*) > 0
union all
select 'fct_tender_counts.publication_number', count(*)
from {{ ref('fct_tender_counts') }} f
left join {{ ref('fct_award_notices') }} d on d.publication_number = f.publication_number
where d.publication_number is null
having count(*) > 0
union all
select 'bridge_notice_cpv.publication_number', count(*)
from {{ ref('bridge_notice_cpv') }} f
left join {{ ref('fct_award_notices') }} d on d.publication_number = f.publication_number
where d.publication_number is null
having count(*) > 0
