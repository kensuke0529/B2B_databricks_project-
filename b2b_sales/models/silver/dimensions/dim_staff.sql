with staff as (
    select *
    from {{ref('stg_staff')}}
)
select 
    {{ dbt_utils.generate_surrogate_key(['staff_id','valid_from']) }} as staff_sk,
    staff_id,
    staff_name,
    department,
    branch,
    region,
    valid_from,
    valid_to,
    is_current
from staff