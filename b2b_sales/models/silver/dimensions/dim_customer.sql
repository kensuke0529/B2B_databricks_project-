with customers as (
    select *
    from {{ref('stg_customers')}}
)
select
    {{ dbt_utils.generate_surrogate_key(['customer_id','valid_from']) }} as customer_sk,
    customer_id,
    customer_name,
    industry,
    company_size,
    valid_from,
    valid_to,
    is_current
from customers