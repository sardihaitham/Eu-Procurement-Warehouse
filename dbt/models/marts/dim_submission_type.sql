-- Reference data kept in seeds/seed_submission_types.csv.
select submission_type_key, submission_type_name, submission_group
from {{ ref('seed_submission_types') }}
