-- アカウント・サブカテゴリMartが現行顧客と現行商品の組み合わせを網羅しているか確認

with expected_combinations as (
    select
        cus.customer_id,
        product.category,
        product.subcategory
    from (
        select distinct customer_id from {{ ref('dim_customer') }} where is_current = true
    ) as cus
    cross join (
        select distinct category, subcategory
        from {{ ref('dim_product') }}
        where is_current = true and category is not null
    ) as product
)

select
    'missing' as failure,
    expected.customer_id,
    expected.category,
    expected.subcategory
from expected_combinations as expected
left join {{ ref('mart_account_subcategory') }} as actual
    on actual.customer_id = expected.customer_id
    and actual.category = expected.category
    and (
        actual.subcategory = expected.subcategory
        or (actual.subcategory is null and expected.subcategory is null)
    )
where actual.customer_id is null

union all

select
    'unexpected' as failure,
    actual.customer_id,
    actual.category,
    actual.subcategory
from {{ ref('mart_account_subcategory') }} as actual
left join expected_combinations as expected
    on expected.customer_id = actual.customer_id
    and expected.category = actual.category
    and (
        expected.subcategory = actual.subcategory
        or (expected.subcategory is null and actual.subcategory is null)
    )
where expected.customer_id is null or expected.category is null
