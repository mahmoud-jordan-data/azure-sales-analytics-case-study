/*
  salon_sales_kpis.sql
  ---------------------------------------------------------------------------
  Salon-channel KPI queries for Azure Synapse Analytics (dedicated SQL pool
  / serverless SQL pool compatible T-SQL).

  IMPORTANT -- case-study sample code:
  * This file uses a GENERIC, illustrative schema only. It contains no client
    data, no real company table names, and no production credentials.
  * Adapt table/column names to your own gold-layer model before running it.

  Assumed generic schema (gold layer):
    sales_orders  : one row per order line
        order_id      (order identifier; repeats across lines of one order)
        order_date    (date of the order)
        salon_id      (foreign key to salons)
        product_id    (foreign key to products)
        quantity      (units sold on the line)
        net_amount    (line revenue after discounts, in reporting currency)
    salons        : one row per salon account
        salon_id, salon_name, territory, city, is_active
    products      : one row per SKU
        product_id, sku, product_name, brand, category
*/

/* ===========================================================================
   1) Monthly sales by salon and brand
   ---------------------------------------------------------------------------
   Purpose : track how each salon performs month over month, split by brand,
             so brand managers and territory reps can spot growth/decline.
   Grain   : one row per month x salon x brand.
   =========================================================================== */
SELECT
    DATEFROMPARTS(YEAR(o.order_date), MONTH(o.order_date), 1) AS sales_month,
    s.salon_id,
    s.salon_name,
    s.territory,
    p.brand,
    COUNT(DISTINCT o.order_id)        AS orders_count,
    SUM(o.quantity)                   AS units_sold,
    SUM(o.net_amount)                 AS net_sales
FROM sales_orders AS o
INNER JOIN salons   AS s ON s.salon_id   = o.salon_id
INNER JOIN products AS p ON p.product_id = o.product_id
GROUP BY
    DATEFROMPARTS(YEAR(o.order_date), MONTH(o.order_date), 1),
    s.salon_id,
    s.salon_name,
    s.territory,
    p.brand
ORDER BY sales_month, s.salon_name, p.brand;


/* ===========================================================================
   2) Repeat order rate (salon retention)
   ---------------------------------------------------------------------------
   Purpose : share of salons that ordered more than once in the period.
             A rising rate suggests the channel is retaining accounts;
             a falling rate is an early churn warning.
   Definition: salons with >= 2 distinct orders / all salons that ordered.
   Note    : adjust the date filter to the reporting period you need.
   =========================================================================== */
WITH salon_orders AS (
    SELECT
        salon_id,
        COUNT(DISTINCT order_id) AS orders_count
    FROM sales_orders
    WHERE order_date >= DATEADD(MONTH, -12, CAST(GETDATE() AS DATE))  -- last 12 months
    GROUP BY salon_id
)
SELECT
    COUNT(*)                                                   AS ordering_salons,
    SUM(CASE WHEN orders_count >= 2 THEN 1 ELSE 0 END)        AS repeat_salons,
    CAST(SUM(CASE WHEN orders_count >= 2 THEN 1 ELSE 0 END) AS DECIMAL(10, 4))
        / NULLIF(COUNT(*), 0)                                  AS repeat_order_rate
FROM salon_orders;


/* ===========================================================================
   3) Average order value (AOV)
   ---------------------------------------------------------------------------
   Purpose : average revenue per order, overall and per territory, to compare
             basket size across regions and over time.
   Definition: total net sales / number of distinct orders.
   =========================================================================== */
SELECT
    s.territory,
    COUNT(DISTINCT o.order_id)                     AS orders_count,
    SUM(o.net_amount)                              AS net_sales,
    SUM(o.net_amount) / NULLIF(COUNT(DISTINCT o.order_id), 0)
                                                   AS average_order_value
FROM sales_orders AS o
INNER JOIN salons AS s ON s.salon_id = o.salon_id
GROUP BY s.territory
ORDER BY average_order_value DESC;


/* ===========================================================================
   4) Inactive salons -- no order in the last 60 days
   ---------------------------------------------------------------------------
   Purpose : reactivation list for sales reps. Includes active salons that
             have never ordered (last_order_date IS NULL) as well as salons
             whose most recent order is older than 60 days.
   =========================================================================== */
SELECT
    s.salon_id,
    s.salon_name,
    s.territory,
    s.city,
    MAX(o.order_date)                              AS last_order_date,
    DATEDIFF(DAY, MAX(o.order_date), CAST(GETDATE() AS DATE))
                                                   AS days_since_last_order
FROM salons AS s
LEFT JOIN sales_orders AS o ON o.salon_id = s.salon_id
WHERE s.is_active = 1
GROUP BY s.salon_id, s.salon_name, s.territory, s.city
HAVING MAX(o.order_date) IS NULL
    OR MAX(o.order_date) < DATEADD(DAY, -60, CAST(GETDATE() AS DATE))
ORDER BY days_since_last_order DESC;


/* ===========================================================================
   5) Top SKUs by net sales
   ---------------------------------------------------------------------------
   Purpose : identify the products driving revenue in the salon channel,
             with units and the number of salons buying each SKU (reach).
   =========================================================================== */
SELECT TOP (20)
    p.sku,
    p.product_name,
    p.brand,
    p.category,
    SUM(o.quantity)                   AS units_sold,
    SUM(o.net_amount)                 AS net_sales,
    COUNT(DISTINCT o.salon_id)        AS salons_buying
FROM sales_orders AS o
INNER JOIN products AS p ON p.product_id = o.product_id
GROUP BY p.sku, p.product_name, p.brand, p.category
ORDER BY net_sales DESC;


/* ===========================================================================
   6) Territory performance summary
   ---------------------------------------------------------------------------
   Purpose : one-row-per-territory scorecard for management reviews:
             sales, orders, active ordering salons, AOV and sales per salon.
   =========================================================================== */
SELECT
    s.territory,
    SUM(o.net_amount)                              AS net_sales,
    COUNT(DISTINCT o.order_id)                     AS orders_count,
    COUNT(DISTINCT o.salon_id)                     AS ordering_salons,
    SUM(o.net_amount) / NULLIF(COUNT(DISTINCT o.order_id), 0)
                                                   AS average_order_value,
    SUM(o.net_amount) / NULLIF(COUNT(DISTINCT o.salon_id), 0)
                                                   AS sales_per_salon
FROM sales_orders AS o
INNER JOIN salons AS s ON s.salon_id = o.salon_id
GROUP BY s.territory
ORDER BY net_sales DESC;
