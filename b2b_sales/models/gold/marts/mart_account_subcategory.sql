{% set event_score = 1.0 %}
{% set peer_adoption_weight = 0.5 %}
{% set min_peer_count = 5 %}
{% set as_of = "cast('" ~ var('as_of_date', '2026-12-25') ~ "' as date)" %}

with sales as (
    -- 顧客×サブカテゴリの直近3年実績
    select
        customer.customer_id,
        product.category,
        product.subcategory,
        sum(sales.amount) as net_sales_3y,
        sum(sales.unit_price * sales.quantity) / nullif(sum(sales.quantity), 0) as avg_unit_price
    from {{ ref('fct_sales') }} as sales
    inner join {{ ref('dim_customer') }} as customer on sales.customer_sk = customer.customer_sk
    inner join {{ ref('dim_product') }} as product on sales.product_sk = product.product_sk
    where sales.order_date between {{ date_months_ago(as_of, 36) }} and {{ as_of }}
    group by customer.customer_id, product.category, product.subcategory
),

accounts as (
    -- 全顧客×全サブカテゴリと、同業(業種・規模)の集計
    select
        customer.customer_id,
        customer.customer_name,
        customer.industry,
        customer.company_size,
        product.category,
        product.subcategory,
        coalesce(sales.net_sales_3y, 0) as net_sales_3y,
        sales.avg_unit_price,
        coalesce(sales.net_sales_3y, 0) > 0 as is_purchased_3y,
        count(*) over (partition by customer.industry, customer.company_size, product.category, product.subcategory) - 1 as peer_count,
        sum(case when sales.net_sales_3y > 0 then 1 else 0 end) over (partition by customer.industry, customer.company_size, product.category, product.subcategory) as cohort_adopter_count
    from {{ ref('dim_customer') }} as customer
    cross join (
        select distinct category, subcategory
        from {{ ref('dim_product') }}
        where is_current = true and category is not null and subcategory is not null
    ) as product
    left join sales on customer.customer_id = sales.customer_id and product.category = sales.category and product.subcategory = sales.subcategory
    where customer.is_current = true
),

activities as (
    -- 顧客×対象カテゴリ(GENERAL含む)の活動集計
    select
        customer_id,
        target_category as category,
        sum(case when trim(event_type) = '個別提案' then 1 else 0 end) as proposal_count,
        sum(case when upper(trim(outcome)) = 'LOST' then 1 else 0 end) as lost_count,
        max(case
            when event_type = 'イベント'
                and upper(trim(outcome)) = 'ATTENDED'
                and activity_date between {{ date_months_ago(as_of, 12) }} and {{ as_of }}
            then 1 else 0
        end) as has_recent_event,
        {{ ordered_string_agg('activity_log', "' -> '", ['activity_date', 'activity_id']) }} as activity_history
    from {{ ref('fct_sales_activities') }}
    where target_category is not null
    group by customer_id, target_category
),

current_branches as (
    -- 直近の活動を担当したスタッフの支店
    select latest.customer_id, staff.branch as current_branch
    from (
        select
            customer_id,
            staff_id,
            row_number() over (partition by customer_id order by activity_date desc, activity_id desc) as row_num
        from {{ ref('fct_sales_activities') }}
        where activity_date <= {{ as_of }}
    ) as latest
    left join {{ ref('dim_staff') }} as staff on latest.staff_id = staff.staff_id and staff.is_current = true
    where latest.row_num = 1
),

open_complaints as (
    -- 未解決クレームの件数と最新の概要
    select customer_id, open_complaint_count, summary_text as open_complaint_summary
    from (
        select
            customer_id,
            summary_text,
            count(*) over (partition by customer_id) as open_complaint_count,
            row_number() over (partition by customer_id order by created_at desc, ticket_id desc) as row_num
        from {{ ref('stg_support_tickets') }}
        where ticket_status = 'OPEN' and category = 'クレーム' and cast(created_at as date) <= {{ as_of }}
    ) as ranked
    where row_num = 1
),

features as (
    select
        accounts.customer_id,
        accounts.customer_name,
        accounts.industry,
        accounts.company_size,
        accounts.category,
        accounts.subcategory,
        accounts.net_sales_3y,
        accounts.avg_unit_price,
        accounts.is_purchased_3y,
        coalesce(category_act.has_recent_event, 0) = 1 as has_recent_event,
        accounts.peer_count,
        -- 同業が少ない場合は null
        case when accounts.peer_count >= {{ min_peer_count }} then
            cast(
                accounts.cohort_adopter_count - case when accounts.is_purchased_3y then 1 else 0 end
                as double
            ) / accounts.peer_count
        end as peer_adoption_rate,
        coalesce(category_act.proposal_count, 0) as proposal_count,
        coalesce(category_act.lost_count, 0) as lost_count,
        category_act.activity_history as category_activities,
        general_act.activity_history as general_activities,
        branches.current_branch,
        coalesce(complaints.open_complaint_count, 0) as open_complaint_count,
        complaints.customer_id is not null as has_open_complaint,
        complaints.open_complaint_summary
    from accounts
    left join activities as category_act on accounts.customer_id = category_act.customer_id and accounts.category = category_act.category
    left join activities as general_act on accounts.customer_id = general_act.customer_id and general_act.category = 'GENERAL'
    left join current_branches as branches on accounts.customer_id = branches.customer_id
    left join open_complaints as complaints on accounts.customer_id = complaints.customer_id
),

scored as (
    select
        *,
        case when is_purchased_3y or has_open_complaint then 0.0
            else
                case when has_recent_event then {{ event_score }} else 0.0 end
                + coalesce(peer_adoption_rate, 0) * {{ peer_adoption_weight }}
        end as cross_sell_score
    from features
)

select
    *,
    case when cross_sell_score > 0 then nullif(
        concat_ws(
            ' / ',
            case when has_recent_event then '直近1年イベント参加あり' end,
            case when peer_adoption_rate is not null then
                concat('同業種導入率 ', cast(round(peer_adoption_rate * 100) as integer), '%')
            end
        ),
        ''
    ) end as recommendation_reason,
    case when cross_sell_score > 0 then row_number() over (partition by customer_id order by cross_sell_score desc, peer_adoption_rate desc nulls last, category, subcategory)
    end as rec_rank
from scored