with base as (
    select 
        product_id,
        product_name,
        UPPER(TRIM(category)) as category,
        subcategory,
        list_price,
        valid_from,
        valid_to,
        is_current
    from {{source('bronze','raw_products')}}
)

select 
    product_id,
    product_name,
    category,
    subcategory,
    list_price:: decimal as list_price,
    valid_from:: date as valid_from,
    valid_to:: date as valid_to,
    is_current
from base