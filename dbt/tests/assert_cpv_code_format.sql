{{ config(severity='warn') }}

-- Warns if a CPV code is not exactly eight digits.
select publication_number, cpv_code
from {{ ref('stg_ted__notice_cpv') }}
where cpv_code !~ '^[0-9]{8}$'
