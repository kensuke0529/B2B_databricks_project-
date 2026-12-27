with base as (
    select 
        staff_id,
        staff_name,
        department,
        branch,
        region,
        valid_from,
        valid_to,
        is_current
    from {{source('bronze','raw_staff')}}
)

select 
    staff_id,
    staff_name,
    department,
    branch,
    region,
    valid_from:: date as valid_from,
    valid_to:: date as valid_to,
    is_current
from base