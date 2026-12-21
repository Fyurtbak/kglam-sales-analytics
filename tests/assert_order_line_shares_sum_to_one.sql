select
    channel,
    order_id,
    SUM(line_share_of_order) as toplam_pay
from {{ ref('fct_order_lines') }}
group by channel, order_id
having ABS(SUM(line_share_of_order) - 1) > 0.0001