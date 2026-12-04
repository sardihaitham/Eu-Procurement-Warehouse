-- Each notice identifier must have exactly one current version.
select coalesce(notice_identifier, publication_number) as notice,
       count(*) filter (where is_latest_version) as latest_versions
from {{ ref('stg_ted__notices') }}
group by 1
having count(*) filter (where is_latest_version) <> 1
