{#
    Helpers for the JSON that the TED API returns. A field can be missing,
    a single value, or a list, so these macros make every case behave the same.
    Pass the JSON expression as a string, for example "payload -> 'buyer-country'".
#}

{# Always returns a JSON array: missing -> [], single value -> [value], list -> list. #}
{% macro jsonb_as_array(expr) -%}
(case
    when ({{ expr }}) is null or jsonb_typeof({{ expr }}) = 'null' then '[]'::jsonb
    when jsonb_typeof({{ expr }}) = 'array' then ({{ expr }})
    else jsonb_build_array({{ expr }})
end)
{%- endmacro %}

{#
    TED returns names keyed by language, for example {"deu": ["Name"]}.
    Pick the English list if there is one, otherwise the first language present.
#}
{% macro jsonb_lang_array(expr) -%}
(case
    when jsonb_typeof({{ expr }}) = 'object' then coalesce(
        ({{ expr }}) -> 'eng',
        (select t.v from jsonb_each({{ expr }}) as t(k, v) limit 1)
    )
    else {{ jsonb_as_array(expr) }}
end)
{%- endmacro %}

{# First value as text: the first list element, or the value itself if it is not a list. #}
{% macro jsonb_first_text(expr) -%}
(case
    when jsonb_typeof({{ expr }}) = 'array' then ({{ expr }}) ->> 0
    when jsonb_typeof({{ expr }}) in ('string', 'number', 'boolean') then ({{ expr }}) #>> '{}'
end)
{%- endmacro %}

{# A number only if the JSON value really is a number; anything else becomes NULL. #}
{% macro jsonb_number(expr) -%}
(case
    when jsonb_typeof({{ expr }}) = 'number' then (({{ expr }}) #>> '{}')::numeric
end)
{%- endmacro %}
