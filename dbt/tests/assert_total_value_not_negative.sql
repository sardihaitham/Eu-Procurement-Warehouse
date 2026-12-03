-- Fails if a negative value gets through the cleaning rule in stg_ted__notices.
-- (The raw negative values are kept in total_value_raw and are not checked here.)
select publication_number, total_value
from {{ ref('stg_ted__notices') }}
where total_value < 0
