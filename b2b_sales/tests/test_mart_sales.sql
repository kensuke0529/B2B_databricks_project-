-- fct_salesは全ての売り上げ記録（キャンセル、Null等）を含んでおり、stagingとfctの注文数、金額が同じであるかテスト

with sales_comparison as (
    select
        coalesce(staged.sales_id, fact.sales_id) as sales_id,
        staged.row_count as staged_row_count,
        fact.row_count as fact_row_count,
        staged.total_amount as staged_total_amount,
        fact.total_amount as fact_total_amount
    from (
        select sales_id, count(*) as row_count, sum(amount) as total_amount from {{ ref('stg_sales') }} group by sales_id
    ) as staged
    full outer join (
        select sales_id, count(*) as row_count, sum(amount) as total_amount from {{ ref('fct_sales') }} group by sales_id
    ) as fact on staged.sales_id = fact.sales_id
)

-- 一方がNullの際も条件で弾けるように’is ditinct from’を使う
select *
from sales_comparison
where staged_row_count is distinct from fact_row_count
   or fact_row_count is distinct from 1
   or staged_total_amount is distinct from fact_total_amount
