{#
    Use the schema names we asked for (staging, marts) exactly as written.
    dbt's default would glue the target schema in front, giving "staging_staging".
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
