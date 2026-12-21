select
    order_id,
    sku,
    count(*) as tekrar_sayisi
from {{ ref('stg_trendyol_orders') }}
group by order_id, sku
having count(*) > 1
