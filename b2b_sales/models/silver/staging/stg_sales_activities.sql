with base as (
    select 
        activity_id,
        customer_id,
        staff_id,
        target_category,
        event_type,
        activity_date,
        outcome,
        linked_order_id,
        memo_text
    from {{source('bronze','raw_sales_activities')}}
)

select 
    activity_id,
    customer_id,
    staff_id,
    UPPER(TRIM(target_category)) as target_category,
    TRIM(event_type) as event_type,
    activity_date:: date as activity_date,
    UPPER(outcome) as outcome,
    linked_order_id,
    TRIM(memo_text) as memo_text
from base