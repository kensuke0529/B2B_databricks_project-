select
    customer_id,
    top1_recommended_category,
    top1_recommended_subcategory
from {{ ref('mart_account_rec') }}
where has_open_complaint
    and (
        top1_recommended_category is not null
        or top1_recommended_subcategory is not null
        or top1_cross_sell_score is not null
        or top1_recommendation_reason is not null
    )
