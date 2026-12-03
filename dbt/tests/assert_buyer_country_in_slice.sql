{{ config(severity='warn') }}

-- Warns if a notice with exactly one buyer country is outside Germany, France and Austria.
-- We found every notice through one of those countries, so this should never happen.
-- Joint purchases (buyer_country = 'MULTI') are expected and are not checked here.
select publication_number, buyer_country, buyer_countries
from {{ ref('stg_ted__notices') }}
where buyer_country <> 'MULTI'
  and buyer_country not in ('DEU', 'FRA', 'AUT')
