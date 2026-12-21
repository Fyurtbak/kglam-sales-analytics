# K-Glam Sales Analytics

End-to-end analytics on five years of order data from my own e-commerce business, K-Glam (Korean cosmetics, Turkey).
Raw exports from two sales channels (own Wix store and the Trendyol marketplace) are cleaned, modelled and tested in
**BigQuery + dbt**, analysed in **Python**, and presented in a **Power BI** dashboard.

The business questions:

1. **When** should we advertise? (hour, weekday, start vs. end of month)
2. **Which products** should we advertise, and how much can we spend per sale?
3. **How profitable** is each sales channel?

---

## Stack

| Layer | Tool |
|---|---|
| Ingestion & PII removal | Python (pandas) in Google Colab |
| Warehouse | Google BigQuery |
| Transformation & tests | dbt Cloud (staging → seeds → marts) |
| Analysis & ML | Python: pandas, scikit-learn, statsmodels |
| Dashboard | Power BI (Import mode) |
| Version control | Git / GitHub |

## Pipeline

```
Wix CSV + 48 Trendyol Excel files
        │  Colab: drop personal data, hash e-mails, load as STRING
        ▼
BigQuery  kglam_raw  (wix_orders, trendyol_orders, usd_try_daily)
        │
        ▼
dbt staging (views)          dbt seeds (CSV, versioned)
  stg_wix_orders               product_costs     (34 products, USD)
  stg_trendyol_orders          product_mapping   (Wix names / Trendyol barcodes → product)
  stg_usd_try_rates            yearly_costs      (box & shipping per year)
        │                             │
        └──────────────┬──────────────┘
                       ▼
            dbt mart (table): fct_order_lines
            one row per order line, with cost, commission, shipping and profit
                       │
          ┌────────────┴────────────┐
          ▼                         ▼
   Colab: analysis & ML        Power BI dashboard
```

## Data

| Source | Period | Orders | Order lines |
|---|---|---|---|
| Wix (own store) | Feb 2021 – Mar 2026 | 1,676 | 2,212 |
| Trendyol (marketplace) | Jan 2022 – Dec 2025 | 2,979 | 3,140 |
| **Total** | | **4,655** | **5,352** |

After removing cancellations, returns and test orders: **4,589 orders** and a **27.3 % profit margin**
on in-scope products (revenue excl. VAT). Absolute revenue and profit figures are intentionally not published.

> **Note on the cost data in this repository.** Supplier prices (`seeds/product_costs.csv`) and box / shipping costs
> (`seeds/yearly_costs.csv`) are **representative values**, not the company's real purchase costs, which are
> commercially confidential. The pipeline, models and tests are unchanged and run as-is. All results in this README
> were computed with the real costs. Notebook outputs are cleared for the same reason.

## Data cleaning decisions

- **Privacy first.** Names, phone numbers, addresses, e-mails, tax IDs and tracking codes are removed in Python
  *before* anything reaches BigQuery. Customer e-mails are replaced by a salted SHA-256 hash, so repeat customers
  can be counted without being identifiable. The salt is kept in Colab Secrets, never in code.
- **Everything loads as STRING**; types are cast in dbt staging, so cleaning rules live in one place.
- **Duplicates:** 34 Trendyol lines appeared in two monthly exports at month boundaries; removed with
  `QUALIFY ROW_NUMBER()`, guarded by a grain test.
- **Product matching:** Wix is matched by product name (SKU often empty), Trendyol by barcode (names change over time).
  53 Wix names and 50 barcodes map to 34 products. All non-matching lines were verified to be other brands
  (210 Trendyol, 454 Wix lines).
- **Weekend FX rates** are forward-filled from Friday's close (no look-ahead).

## Profit model

```
revenue (excl. VAT) = (line amount + allocated customer-paid shipping) / 1.2
unit cost (TRY)     = supplier price (USD) × USD/TRY on order date × 1.2 transport × 1.2 excise × 1.2 import VAT
profit              = revenue − product cost − marketplace commission − allocated box − allocated shipping
```

Order-level costs (box, shipping) are allocated to lines in proportion to line value with a window function;
a test checks that the shares of every order sum to 1.
Profit is calculated only for the main brand (Purito); other brands count in revenue but not in profit.

## Tests

27 dbt tests, all passing: `not_null`, `unique`, `accepted_values`, `relationships`
(every mapped product must have a cost) and singular tests for grain and allocation.

## Key findings

**Timing**
- **Start of month is strongest.** Orders per day are **18.5 % lower at the end of the month** than in the first
  10 days (Poisson regression controlling for demand level; 95 % CI −24.7 % to −11.8 %, p < 0.001).
- **02:00–08:00 is dead**; demand runs from 10:00 to midnight and peaks at **21:00–23:00**.
- Sunday afternoon and evening concentrate orders, but daily totals do not differ significantly between weekdays:
  the hour matters more than the day.

**Channels**
- Trendyol brings volume, Wix brings margin: Trendyol margin **22–27 %**, Wix **41–46 %**
  (no commission, customers mostly pay shipping).
- 2025 was Trendyol's best revenue year but its lowest margin (21.7 %), as commission rose to 19 %
  and shipping costs per parcel kept rising.

**Products**
- BB cream is the engine: **1,834 units and ~41 % of total profit**.
- Highest profit per unit, relative to BB cream: Daily Sunscreen (**1.7×**, 37 % margin),
  Squalane Oil (**1.7×**, 50 % margin), Oat Calming Gel Cream (**1.5×**), Deep Sea Cream (**1.35×**, 2nd best seller).
- Eye cream (**0.35×**, 12.6 % margin) and fermented essence (**0.38×**, 13.1 % margin) barely make money;
  cheap items sold alone can be loss-making because box and shipping are fixed.
- **Profit per unit = break-even advertising cost per sale**, which turns the table into a budget rule.

## Machine learning

Goal: forecast daily orders and see which factors matter.

| Model | MAE (orders/day) |
|---|---|
| Baseline: training mean | 1.61 |
| Random Forest, calendar features only | 1.85 |
| Random Forest + 28-day lagged average | **1.26** (−22 % vs. baseline) |

- Time-based split: train Jan 2022 – Jun 2025, test Jul – Dec 2025.
- The first model lost to the baseline because demand in the test period was about half of training
  (2.74 → 1.49 orders/day, a distribution shift). A leakage-safe lagged feature (`shift(1).rolling(28)`) fixed it.
- Permutation importance showed calendar effects are small relative to noise at 1–3 orders/day, so timing
  recommendations are based on the Poisson model on the full period rather than on the forecasting model.

## Dashboard

Power BI, Import mode, reading `fct_order_lines` directly from BigQuery:
KPI cards, weekday × hour heatmap, share of profit by product, orders by channel and year, orders by month period.
Business logic lives in dbt; Power BI only holds display measures.

![K-Glam sales dashboard](dashboard/kglam_dashboard.png)

*Shared version: absolute revenue and profit are replaced by shares and order counts.
The internal version with full figures can be shown in a live demo.*

## Assumptions & limitations

- FX: Yahoo Finance daily close, not the official central-bank rate.
- Import VAT is conservatively counted as a cost.
- Wix shipping costs per year are estimates.
- **No advertising spend data**: profit is before marketing, and influencer effects can only be seen indirectly.
- Trendyol data covers 2022–2025 only; 2021 and 2026 contain Wix only.

## Next steps

I plan to use these findings for the launch of my own brand, MiYUNGi: timing posts and influencer campaigns to the
start of the month and evening hours, and using profit per unit as the ceiling for cost per acquisition.
From day one I will collect what was missing here: ad spend, influencer post dates and per-influencer discount codes,
so the same pipeline can measure campaign impact directly.

## Repository structure

```
models/
  staging/   stg_wix_orders, stg_trendyol_orders, stg_usd_try_rates + sources and tests
  marts/     fct_order_lines + tests
seeds/       product_costs, product_mapping, yearly_costs + tests
tests/       singular tests (grain, allocation)
notebooks/   01 data preparation, 02 analysis & ML
dashboard/   Power BI screenshot (shared version)
```

Raw exports are not included in the repository.
