{#
    Surrogate key for a buyer: a hash of the normalised name plus the country.
    Normalising = lower case, trimmed, runs of spaces collapsed. Different spellings of the
    same buyer still get different keys. That is a known limit (see docs/data-model.md).
    Notices without a buyer name share one "unknown buyer" key per country.
#}
{% macro buyer_key(name_expr, country_expr) -%}
md5(
    lower(regexp_replace(trim(coalesce({{ name_expr }}, '')), '[[:space:]]+', ' ', 'g'))
    || '|' || {{ country_expr }}
)
{%- endmacro %}

{# Integer date key such as 20250114, matching dim_date.date_key. #}
{% macro date_key(date_expr) -%}
(to_char({{ date_expr }}, 'YYYYMMDD'))::int
{%- endmacro %}
