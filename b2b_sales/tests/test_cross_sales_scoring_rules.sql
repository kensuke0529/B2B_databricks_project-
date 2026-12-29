{% set as_of_date = var('as_of_date', '2026-12-25') %}
{% set event_score = 1.0 %}
{% set peer_adoption_weight = 0.5 %}

with params as (
    select cast('{{ as_of_date }}' as date) as as_of_date
),

expected_events as (
    select
        account.customer_id,
        account.category,
        max(case when activity.activity_id is not null then 1 else 0 end) = 1 as has_recent_event
    from {{ ref('mart_account_subcategory') }} as account
    left join {{ ref('fct_sales_activities') }} as activity
        on activity.customer_id = account.customer_id
        and activity.target_category = account.category
        and activity.event_type = 'イベント'
        and upper(trim(activity.outcome)) = 'ATTENDED'
        and activity.activity_date >= {{ date_months_ago('(select as_of_date from params)', 12) }}
        and activity.activity_date <= (select as_of_date from params)
    group by account.customer_id, account.category
),

expected_ranks as (
    select
        customer_id,
        category,
        subcategory,
        row_number() over (
            partition by customer_id
            order by
                cross_sell_score desc,
                peer_adoption_rate desc nulls last,
                category asc,
                subcategory asc
        ) as rec_rank
    from {{ ref('mart_account_subcategory') }}
    where cross_sell_score > 0
),

failures as (
    select
        'event_flag_mismatch' as failure,
        account.customer_id,
        account.category,
        account.subcategory
    from {{ ref('mart_account_subcategory') }} as account
    left join expected_events as expected
        on account.customer_id = expected.customer_id
        and account.category = expected.category
    where account.has_recent_event <> coalesce(expected.has_recent_event, false)

    union all

    select
        'score_mismatch' as failure,
        customer_id,
        category,
        subcategory
    from {{ ref('mart_account_subcategory') }}
    where cross_sell_score <> case
        when is_purchased_3y or has_open_complaint then 0.0
        else
            case when has_recent_event then {{ event_score }} else 0.0 end
            + case
                when peer_count >= 5 then
                    coalesce(peer_adoption_rate, 0) * {{ peer_adoption_weight }}
                else 0.0
            end
    end
        or (cross_sell_score > 0 and recommendation_reason is null)
        or (cross_sell_score = 0 and rec_rank is not null)

    union all

    select
        'rank_mismatch' as failure,
        account.customer_id,
        account.category,
        account.subcategory
    from {{ ref('mart_account_subcategory') }} as account
    left join expected_ranks as expected
        on account.customer_id = expected.customer_id
        and account.category = expected.category
        and account.subcategory = expected.subcategory
    where account.rec_rank is distinct from expected.rec_rank
)

select *
from failures
