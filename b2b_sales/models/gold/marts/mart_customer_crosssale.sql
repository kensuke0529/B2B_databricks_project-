-- 商品カテゴリの一覧作成
with product_categories as (
    select distinct category
    from {{ ref('dim_product') }}
    where is_current = true and category is not null
),

-- 顧客＊商品の組み合わせ
customer_category as (
    select
        c.customer_id,
        c.customer_name,
        c.industry,
        c.company_size,
        pc.category
    from {{ ref('dim_customer') }} as c
    cross join product_categories as pc
    where c.is_current = true
),

-- 3年平均
sales_by_customer_category as (
    select
        customer.customer_id,
        product.category,
        sum(sales.amount) as net_sales_3y,
        sum(sales.unit_price * sales.quantity) / nullif(sum(sales.quantity), 0) as avg_unit_price
    from {{ ref('fct_sales') }} as sales
    inner join {{ ref('dim_customer') }} as customer on sales.customer_sk = customer.customer_sk
    inner join {{ ref('dim_product') }} as product on sales.product_sk = product.product_sk
    where sales.order_date >= current_date - interval 3 years and sales.order_date <= current_date
    group by customer.customer_id, product.category
),

--　客・カテゴリごとのアクション
activities_by_customer_category as (
    select
        customer_id,
        target_category as category,
        sum(case when trim(event_type) = '個別提案' then 1 else 0 end) as proposal_count,
        sum(case when upper(trim(outcome)) = 'LOST' then 1 else 0 end) as lost_count,

        -- AIにメモを渡せるように一つのデータにまとめる
        string_agg(activity_log, ' -> ' order by activity_date, activity_id) as category_activitie
    from {{ ref('fct_sales_activities') }}
    where target_category is not null and target_category <> 'GENERAL'
    group by customer_id, target_category
),

-- Generalのイベントに参加した客について
general_activities as (
    select
        customer_id,
        string_agg(activity_log, ' -> ' order by activity_date, activity_id) as general_activities
    from {{ ref('fct_sales_activities') }}
    where target_category = 'GENERAL'
    group by customer_id
),

--　直近の活動担当者の所属している支店
current_branch_by_customer as (
    select
        las.customer_id,
        staff.branch as current_branch
    from (
        select
            customer_id,
            staff_id,
            row_number() over (partition by customer_id order by activity_date desc, activity_id desc) as row_num
        from {{ ref('fct_sales_activities') }}
    ) as las
    left join {{ ref('dim_staff') }} as staff on las.staff_id = staff.staff_id and staff.is_current = true
    where las.row_num = 1
),

-- 客ごとの未解決クレーム件数 ＆ 最新クレーム詳細
open_complaints_by_customer as (
    select
        customer_id,
        open_complaint_count,
        summary_text as open_complaint_summary
    from (
        select
            customer_id,
            summary_text,
            count(*) over (partition by customer_id) as open_complaint_count,
            row_number() over (partition by customer_id order by created_at desc, ticket_id desc) as row_num
        from {{ ref('stg_support_tickets') }}
        where ticket_status = 'OPEN' and category = 'クレーム'
    ) as ranked_complaints
    where row_num = 1
)

select
    cc.customer_id,
    cc.customer_name,
    cc.industry,
    cc.company_size,
    cc.category,
    coalesce(s.net_sales_3y, 0) > 0 as is_active_contract,
    coalesce(s.net_sales_3y, 0) as net_sales_3y,
    s.avg_unit_price,
    coalesce(ca.proposal_count, 0) as proposal_count,
    coalesce(ca.lost_count, 0) as lost_count,
    ca.category_activitie,
    ga.general_activities,
    br.current_branch,
    coalesce(oc.open_complaint_count, 0) as open_complaint_count,
    coalesce(oc.open_complaint_count, 0) > 0 as has_open_complaint,
    oc.open_complaint_summary
from customer_category as cc
left join sales_by_customer_category as s on cc.customer_id = s.customer_id and cc.category = s.category
left join activities_by_customer_category as ca on cc.customer_id = ca.customer_id and cc.category = ca.category
left join general_activities as ga on cc.customer_id = ga.customer_id
left join current_branch_by_customer as br on cc.customer_id = br.customer_id
left join open_complaints_by_customer as oc on cc.customer_id = oc.customer_id

