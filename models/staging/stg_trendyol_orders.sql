select
    siparis_numarasi                                              as order_id,
    PARSE_DATETIME('%d.%m.%Y %H:%M', siparis_tarihi)              as order_datetime,
    DATE(PARSE_DATETIME('%d.%m.%Y %H:%M', siparis_tarihi))        as order_date,

    -- ürün
    urun_adi                                                      as product_name,
    barkod                                                        as sku,
    INITCAP(REPLACE(marka, 'İ', 'I'))                             as brand,
    SAFE_CAST(adet as INT64)                                      as quantity,
    SAFE_CAST(birim_fiyati as NUMERIC)                            as unit_price,
   
    -- tutarlar (satır seviyesinde)
    
    SAFE_CAST(satis_tutari as NUMERIC)                            as gross_amount,
    SAFE_CAST(indirim_tutari as NUMERIC)                          as discount_amount,
    SAFE_CAST(faturalanacak_tutar as NUMERIC)                     as net_amount,
    SAFE_CAST(komisyon_orani as NUMERIC)                          as commission_rate,
    SAFE_CAST(faturalanan_kargo_tutari as NUMERIC)                as order_shipping_cost,
    siparis_statusu = 'İade edildi'                               as is_returned,
    -- müşteri
    musteri_siparis_adedi != '1.Sipariş'                          as is_repeat_order,
    NULLIF(cinsiyet, 'Belirtilmemiş')                             as gender,
    yas                                                           as age_group,
    il                                                            as province,
    ilce                                                          as district,

    source_file

from {{ source('kglam_raw', 'trendyol_orders') }}

qualify row_number() over (
    partition by siparis_numarasi, barkod
    order by source_file
) = 1