with base as (
    select 
        ticket_id,
        customer_id,
        created_at,
        category,
        ticket_status,
        summary_text
    from {{source('bronze','raw_support_tickets')}}
)

select 
    ticket_id,
    customer_id,
    created_at,
    TRIM(category) as category,
    UPPER(ticket_status) as ticket_status,
    TRIM(summary_text) as summary_text
from base