with base as (
    select 
        sales_id,
        order_id,
        original_order_id,
        customer_id,
        product_id,
        staff_id,
        order_date,
        unit_price,
        quantity,
        discount,
        amount
    from {{source('bronze','raw_sales')}}
)

select 
    sales_id,
    order_id,
    original_order_id,
    customer_id,
    product_id,
    staff_id,
    order_date:: date as order_date,
    unit_price:: decimal as unit_price,
    quantity:: int as quantity,
    discount:: decimal as discount,
    amount:: decimal as amount
from base