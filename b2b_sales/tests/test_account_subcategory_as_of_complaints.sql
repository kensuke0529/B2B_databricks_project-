{% set as_of_date = var('as_of_date', '2026-12-25') %}

with params as (
    select cast('{{ as_of_date }}' as date) as as_of_date
),

ranked_complaints as (
    select
        customer_id,
        summary_text,
        count(*) over (partition by customer_id) as open_complaint_count,
        row_number() over (partition by customer_id order by created_at desc, ticket_id desc) as row_num
    from {{ ref('stg_support_tickets') }}
    cross join params
    where ticket_status = 'OPEN'
        and category = 'クレーム'
        and cast(created_at as date) <= params.as_of_date
),

expected_complaints as (
    select
        customer_id,
        open_complaint_count,
        summary_text as open_complaint_summary
    from ranked_complaints
    where row_num = 1
)

select
    account.customer_id,
    account.category,
    account.subcategory
from {{ ref('mart_account_subcategory') }} as account
left join expected_complaints as expected
    on account.customer_id = expected.customer_id
where account.open_complaint_count <> coalesce(expected.open_complaint_count, 0)
    or account.open_complaint_summary is distinct from expected.open_complaint_summary
