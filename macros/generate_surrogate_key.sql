{% macro generate_surrogate_key(field_list) %}

    {#
        Generates a surrogate key by concatenating the provided fields
        and hashing the result with MD5.

        Usage:
            {{ generate_surrogate_key(['customer_id', 'subscription_id']) }}

        Returns a VARCHAR column containing the MD5 hash.
    #}

    md5(
        concat_ws(
            '-',
            {% for field in field_list %}
                cast({{ field }} as varchar)
                {%- if not loop.last %}, {% endif %}
            {% endfor %}
        )
    )

{% endmacro %}
