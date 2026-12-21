select
    siparis_numarasi                              as order_id,
    PARSE_DATE('%b %d, %Y', olusturulma_tarihi)   as order_date,
    DATETIME(
        PARSE_DATE('%b %d, %Y', olusturulma_tarihi),
        PARSE_TIME('%I:%M:%S %p', saat)
    )                                             as order_datetime,
    customer_id,

    -- ürün
    oge                                           as product_name,
    varyant                                       as variant,
    stok_kodu                                     as sku,
    SAFE_CAST(adet as INT64)                      as quantity,
    SAFE_CAST(fiyat as NUMERIC)                   as unit_price,

    -- ödeme ve durum
    case
        when lower(odeme_yontemi) like '%iyzico%'                          then 'online_card'
        when lower(odeme_yontemi) in ('offline', 'çevrim dışı', 'manual')  then 'offline'
        else 'other'
    end                                           as payment_channel,
    karsilanma_durumu = 'İptal Edildi'            as is_cancelled,

    -- tutarlar (sipariş seviyesinde)
    SAFE_CAST(gonderim_ucreti as NUMERIC)         as shipping_fee,
    SAFE_CAST(toplam as NUMERIC)                  as order_total,
    SAFE_CAST(net_tutar as NUMERIC)               as order_net_amount,

    -- teslimat bölgesi
    teslimat_eyaleti                              as province_code,
    teslimat_sehri                                as district

from {{ source('kglam_raw', 'wix_orders') }}