-- Reference data kept in seeds/seed_contract_natures.csv.
select contract_nature_key, contract_nature_name
from {{ ref('seed_contract_natures') }}
