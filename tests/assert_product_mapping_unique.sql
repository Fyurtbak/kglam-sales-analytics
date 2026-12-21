select
    channel,
    source_value,
    count(*) as tekrar_sayisi
from {{ ref('product_mapping') }}
group by channel, source_value
having count(*) > 1