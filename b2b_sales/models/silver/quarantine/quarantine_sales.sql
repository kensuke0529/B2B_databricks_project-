with sales as (
    select * from {{ ref('stg_sales') }}
),

cust as (
    select customer_sk, customer_id, valid_from, valid_to
    from {{ ref('dim_customer') }}
),

prod as (
    select product_sk, product_id, valid_from, valid_to
    from {{ ref('dim_product') }}
),

staff as (
    select staff_sk, staff_id, valid_from, valid_to
    from {{ ref('dim_staff') }}
)

select
    sales.*,
    case
        when cust.customer_sk is null then 'MISSING_CUSTOMER_MASTER'
        when prod.product_sk is null then 'MISSING_PRODUCT_MASTER'
        when staff.staff_sk is null then 'MISSING_STAFF_MASTER'
        else 'UNKNOWN'
    end as invalid_reason
from sales
left join cust on sales.customer_id = cust.customer_id and sales.order_date >= cust.valid_from and (cust.valid_to is null or sales.order_date < cust.valid_to)
left join prod on sales.product_id = prod.product_id and sales.order_date >= prod.valid_from and (prod.valid_to is null or sales.order_date < prod.valid_to)
left join staff on sales.staff_id = staff.staff_id and sales.order_date >= staff.valid_from and (staff.valid_to is null or sales.order_date < staff.valid_to)
where cust.customer_sk is null or prod.product_sk is null or staff.staff_sk is null