{{ config(severity='warn') }}

-- Warns about total values that look like test or placeholder entries (1 and 1234 were seen
-- in 2025 data). They are kept, because we cannot prove they are wrong, but should be reviewed.
select publication_number, buyer_name, total_value, total_value_currency
from {{ ref('stg_ted__notices') }}
where is_latest_version
  and total_value in (1, 1234)
