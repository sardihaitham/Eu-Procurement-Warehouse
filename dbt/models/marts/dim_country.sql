-- Reference data kept in seeds/seed_countries.csv.
select country_key, country_name, is_in_slice
from {{ ref('seed_countries') }}
