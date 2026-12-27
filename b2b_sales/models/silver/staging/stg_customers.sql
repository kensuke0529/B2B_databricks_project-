with base as (
    select customer_id,customer_name,industry,company_size,valid_from,valid_to,is_current
    from {{source('bronze','raw_customers')}}
)

select 
    customer_id,
    TRIM(replace(replace(customer_name, '株式会社', ''),'(株)','')) as customer_name,
    industry,
    TRIM(company_size) as company_size, 
    valid_from:: date as valid_from,
    valid_to:: date as valid_to,
    is_current
from base 
