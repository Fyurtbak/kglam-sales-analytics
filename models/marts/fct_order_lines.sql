with wix as (

    select
        'wix'                       as channel,
        order_id,
        order_date,
        order_datetime,
        product_name,
        product_name                as match_value,
        quantity,
        unit_price * quantity       as line_gross_amount,
        CAST(0 AS NUMERIC)          as line_discount_amount,
        unit_price * quantity       as line_net_amount,
        is_cancelled                as is_cancelled_or_returned,
        product_name = 'Test Ürünü' as is_test_order,
        shipping_fee                as order_shipping_revenue,
        CAST(NULL AS NUMERIC)       as order_shipping_cost,
        CAST(0 AS NUMERIC)          as commission_rate
    from {{ ref('stg_wix_orders') }}

),

trendyol as (

    select
        'trendyol'                  as channel,
        order_id,
        order_date,
        order_datetime,
        product_name,
        sku                         as match_value,
        quantity,
        gross_amount                as line_gross_amount,
        discount_amount             as line_discount_amount,
        net_amount                  as line_net_amount,
        is_returned                 as is_cancelled_or_returned,
        false                       as is_test_order,
        CAST(0 AS NUMERIC)          as order_shipping_revenue,
        order_shipping_cost         as order_shipping_cost,
        commission_rate             as commission_rate
    from {{ ref('stg_trendyol_orders') }}

),

all_lines as (

    select * from wix
    union all
    select * from trendyol

),

with_product as (

    select
        l.*,
        m.product_key
    from all_lines as l
    left join {{ ref('product_mapping') }} as m
        on  l.channel = m.channel
        and TRIM(l.match_value) = TRIM(m.source_value)

),

with_costs as (

    select
        p.*,
        c.supplier_price_usd,
        r.usd_try,
        c.supplier_price_usd * r.usd_try * 1.2 * 1.2 * 1.2      as unit_cost_try,
        c.supplier_price_usd * r.usd_try * 1.2 * 1.2 * 1.2
            * p.quantity                                        as line_product_cost_try
    from with_product as p
    left join {{ ref('product_costs') }} as c
        on p.product_key = c.product_key
    left join {{ ref('stg_usd_try_rates') }} as r
        on p.order_date = r.rate_date

),

with_order_costs as (

    select
        c.*,
        y.box_cost_try                                          as order_box_cost_try,
        COALESCE(c.order_shipping_cost, y.wix_shipping_cost_try) as order_shipping_cost_try,
        c.line_net_amount * c.commission_rate / 100             as line_commission_try,
        SAFE_DIVIDE(
            c.line_net_amount,
            SUM(c.line_net_amount) OVER (PARTITION BY c.channel, c.order_id)
        )                                                       as line_share_of_order
    from with_costs as c
    left join {{ ref('yearly_costs') }} as y
        on EXTRACT(YEAR FROM c.order_date) = y.year

),

with_allocation as (

    select
        o.*,
        o.order_shipping_revenue  * o.line_share_of_order       as line_shipping_revenue_try,
        o.order_box_cost_try      * o.line_share_of_order       as line_box_cost_try,
        o.order_shipping_cost_try * o.line_share_of_order       as line_shipping_cost_try,
        o.product_key is not null
            and not o.is_cancelled_or_returned
            and not o.is_test_order                             as is_in_profit_scope
    from with_order_costs as o

),

final as (

    select
        a.*,
        (a.line_net_amount + a.line_shipping_revenue_try) / 1.2 as line_revenue_excl_vat_try,
        case
            when a.is_in_profit_scope then
                (a.line_net_amount + a.line_shipping_revenue_try) / 1.2
                - a.line_product_cost_try
                - a.line_commission_try
                - a.line_box_cost_try
                - a.line_shipping_cost_try
        end                                                     as line_profit_try,

        EXTRACT(HOUR FROM a.order_datetime)                     as order_hour,
        MOD(EXTRACT(DAYOFWEEK FROM a.order_date) + 5, 7) + 1    as order_weekday_num,
        FORMAT_DATE('%A', a.order_date)                         as order_weekday_name,
        EXTRACT(DAYOFWEEK FROM a.order_date) in (1, 7)          as is_weekend,
        case
            when EXTRACT(DAY FROM a.order_date) <= 10 then '1_ay_basi'
            when EXTRACT(DAY FROM a.order_date) <= 20 then '2_ay_ortasi'
            else '3_ay_sonu'
        end                                                     as month_period
    from with_allocation as a

)

select * from final