-- Contract nature must be works, services, supplies or MIXED (or NULL when not reported).
select publication_number, contract_nature
from {{ ref('stg_ted__notices') }}
where contract_nature is not null
  and contract_nature not in ('works', 'services', 'supplies', 'MIXED')
