with sales_activities as (
    select *
    from {{ref('stg_sales_activities')}}

),

staff as(
    select *
    from {{ref('dim_staff')}}
),

customer as (
    select 
        *
    from {{ref('dim_customer')}}
)

select 
    sales_act.activity_id,
    coalesce(staff.staff_sk, '-1') as staff_sk,
    coalesce(cus.customer_sk, '-1') as customer_sk,
    staff.branch,
    sales_act.customer_id,
    sales_act.staff_id,
    sales_act.target_category,
    sales_act.event_type,
    sales_act.activity_date,
    sales_act.outcome,
    sales_act.linked_order_id,
    sales_act.memo_text,
    concat_ws(
            ' | ',
            cast(sales_act.activity_date as varchar),
            nullif(trim(sales_act.event_type), ''),
            nullif(trim(sales_act.outcome), ''),
            nullif(trim(sales_act.memo_text), '')
        ) as activity_log
from sales_activities as sales_act
left join staff on sales_act.staff_id = staff.staff_id
    and sales_act.activity_date >= staff.valid_from
    and (staff.valid_to is null or sales_act.activity_date < staff.valid_to)
left join customer as cus
    on sales_act.customer_id = cus.customer_id
    and sales_act.activity_date >= cus.valid_from
    and (cus.valid_to is null or sales_act.activity_date < cus.valid_to)