-- マートが想定される客*商品の組み合わせを正確に反映しているかテスト

with expected_pairs as (
    select
        cus.customer_id,
        cat.category
    from (
        select distinct customer_id from {{ ref('dim_customer') }} where is_current = true
    ) as cus
    cross join (
        select distinct category from {{ ref('dim_product') }} where is_current = true and category is not null
    ) as cat
)

select
    'missing' as failure,
    expected.customer_id,
    expected.category
from expected_pairs as expected
left join {{ ref('mart_customer_crosssale') }} as actual
    on actual.customer_id = expected.customer_id and actual.category = expected.category
where actual.customer_id is null

union all

select
    'unexpected' as failure,
    actual.customer_id,
    actual.category
from {{ ref('mart_customer_crosssale') }} as actual
left join expected_pairs as expected
    on expected.customer_id = actual.customer_id and expected.category = actual.category
where expected.customer_id is null or expected.category is null
