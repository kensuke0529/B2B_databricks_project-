with sales as (
    select *
    from {{ref('stg_sales')}}
),

staff as(
    select *
    from {{ref('dim_staff')}}
),

product as (
    select *
    from {{ref('dim_product')}}
),

customer as (
    select *
    from {{ref('dim_customer')}}
)

select
    sales.sales_id,
    sales.order_id,
    sales.original_order_id,

    coalesce(cus.customer_sk, '-1') as customer_sk,
    coalesce(prod.product_sk, '-1') as product_sk,
    coalesce(staff.staff_sk, '-1')  as staff_sk,

    sales.order_date,
    sales.quantity,
    sales.unit_price,
    prod.list_price,   
    sales.discount,
    sales.amount
from sales
left join staff
    on sales.staff_id = staff.staff_id
    and sales.order_date >= staff.valid_from
    and (staff.valid_to is null or sales.order_date < staff.valid_to)
left join product as prod
    on sales.product_id = prod.product_id
    and sales.order_date >= prod.valid_from
    and (prod.valid_to is null or sales.order_date < prod.valid_to)
left join customer as cus
    on sales.customer_id = cus.customer_id
    and sales.order_date >= cus.valid_from
    and (cus.valid_to is null or sales.order_date < cus.valid_to)