-- One row per calendar day of 2025, the year in this project's slice.
select
    {{ date_key('d') }}                      as date_key,
    d::date                                  as date_day,
    extract(year from d)::int                as year,
    extract(quarter from d)::int             as quarter,
    extract(month from d)::int               as month,
    trim(to_char(d, 'Month'))                as month_name,
    extract(week from d)::int                as iso_week,
    extract(isodow from d)::int              as iso_weekday,
    trim(to_char(d, 'Day'))                  as weekday_name,
    extract(isodow from d) in (6, 7)         as is_weekend
from generate_series('2025-01-01'::date, '2025-12-31'::date, interval '1 day') as g(d)
