{% macro ordered_string_agg(expression, delimiter, order_by) -%}
    {{ return(adapter.dispatch('ordered_string_agg', 'b2b_sales')(expression, delimiter, order_by)) }}
{%- endmacro %}

{% macro default__ordered_string_agg(expression, delimiter, order_by) -%}
    string_agg({{ expression }}, {{ delimiter }} order by {{ order_by | join(', ') }})
{%- endmacro %}

{% macro databricks__ordered_string_agg(expression, delimiter, order_by) -%}
    concat_ws(
        {{ delimiter }},
        transform(
            array_sort(
                collect_list(
                    named_struct(
                        {% for key in order_by %}
                        'sort_key_{{ loop.index }}', {{ key }},
                        {% endfor %}
                        'value', {{ expression }}
                    )
                )
            ),
            item -> item.value
        )
    )
{%- endmacro %}
