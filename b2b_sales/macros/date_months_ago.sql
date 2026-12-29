{% macro date_months_ago(date_expression, months) -%}
    {{ return(adapter.dispatch('date_months_ago', 'b2b_sales')(date_expression, months)) }}
{%- endmacro %}

{% macro default__date_months_ago(date_expression, months) -%}
    {{ date_expression }} - interval '{{ months }} months'
{%- endmacro %}

{% macro databricks__date_months_ago(date_expression, months) -%}
    add_months({{ date_expression }}, -{{ months }})
{%- endmacro %}
