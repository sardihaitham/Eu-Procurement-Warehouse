-- Fails if anything other than a contract award notice slipped into the raw layer.
select publication_number, notice_type
from {{ ref('stg_ted__notices') }}
where notice_type is distinct from 'can-standard'
