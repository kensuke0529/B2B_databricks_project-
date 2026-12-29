with current_customers as (
    select
        customer_id,
        customer_name,
        industry,
        company_size
    from {{ ref('dim_customer') }}
    where is_current = true
),

account_subcategories as (
    select *
    from {{ ref('mart_account_subcategory') }}
),

customer_features as (
    select
        customer_id,
        max(current_branch) as current_branch,
        max(case when has_open_complaint then 1 else 0 end) = 1 as has_open_complaint,
        max(open_complaint_count) as open_complaint_count,
        max(open_complaint_summary) as open_complaint_summary,
        max(case when category = '複合機・PC' and is_purchased_3y then 1 else 0 end) = 1 as has_mfp_pc,
        max(case when category = '保守サポート' and is_purchased_3y then 1 else 0 end) = 1 as has_maintenance_support,
        max(case when category = 'セキュリティ' and is_purchased_3y then 1 else 0 end) = 1 as has_security,
        max(case when category = 'オフィス通販' and is_purchased_3y then 1 else 0 end) = 1 as has_office_supply
    from account_subcategories
    group by customer_id
),

top_recommendations as (
    select
        customer_id,
        category as top1_recommended_category,
        subcategory as top1_recommended_subcategory,
        cross_sell_score as top1_cross_sell_score,
        recommendation_reason as top1_recommendation_reason
    from account_subcategories
    where rec_rank = 1
)

select
    customer.customer_id,
    customer.customer_name,
    customer.industry,
    customer.company_size,
    features.current_branch,
    coalesce(features.has_open_complaint, false) as has_open_complaint,
    features.open_complaint_count,
    features.open_complaint_summary,
    coalesce(features.has_mfp_pc, false) as has_mfp_pc,
    coalesce(features.has_maintenance_support, false) as has_maintenance_support,
    coalesce(features.has_security, false) as has_security,
    coalesce(features.has_office_supply, false) as has_office_supply,
    recommendation.top1_recommended_category,
    recommendation.top1_recommended_subcategory,
    recommendation.top1_cross_sell_score,
    recommendation.top1_recommendation_reason
from current_customers as customer
left join customer_features as features on customer.customer_id = features.customer_id
left join top_recommendations as recommendation on customer.customer_id = recommendation.customer_id
