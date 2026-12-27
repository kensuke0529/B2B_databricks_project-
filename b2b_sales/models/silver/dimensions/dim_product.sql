with product as (
    select *
    from {{ref('stg_products')}}
)
select 
    {{ dbt_utils.generate_surrogate_key(['product_id','valid_from']) }} as product_sk,
    product_id,
    product_name,
    category,
    subcategory,
    list_price,
    valid_from,
    valid_to,
    is_current
from product