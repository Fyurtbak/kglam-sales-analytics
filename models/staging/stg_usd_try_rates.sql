select
    rate_date,
    ROUND(CAST(usd_try AS NUMERIC), 4)    as usd_try
from {{ source('kglam_raw', 'usd_try_daily') }}