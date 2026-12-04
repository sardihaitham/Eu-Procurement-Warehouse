-- Reference data kept in seeds/seed_cpv_divisions.csv.
select cpv_division_key, cpv_division_name
from {{ ref('seed_cpv_divisions') }}
