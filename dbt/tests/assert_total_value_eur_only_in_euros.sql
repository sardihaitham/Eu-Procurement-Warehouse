-- total_value_eur must only be filled for notices whose single listed currency is EUR.
select publication_number, total_value_eur, total_value_currency
from {{ ref('fct_award_notices') }}
where total_value_eur is not null
  and total_value_currency is distinct from 'EUR'
