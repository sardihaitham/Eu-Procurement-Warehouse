-- Fails if a notice falls outside the slice we loaded (publication year 2025).
select publication_number, publication_date
from {{ ref('stg_ted__notices') }}
where publication_date not between date '2025-01-01' and date '2025-12-31'
