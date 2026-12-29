with current_customers as (
    select distinct customer_id
    from {{ ref('dim_customer') }}
    where is_current = true
)

select
    'missing_from_account_rec' as failure,
    customer.customer_id
from current_customers as customer
left join {{ ref('mart_account_rec') }} as account
    on customer.customer_id = account.customer_id
where account.customer_id is null

union all

select
    'not_in_current_customers' as failure,
    account.customer_id
from {{ ref('mart_account_rec') }} as account
left join current_customers as customer
    on account.customer_id = customer.customer_id
where customer.customer_id is null
