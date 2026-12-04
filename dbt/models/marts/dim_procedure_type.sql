-- Reference data kept in seeds/seed_procedure_types.csv.
select procedure_type_key, procedure_type_name
from {{ ref('seed_procedure_types') }}
