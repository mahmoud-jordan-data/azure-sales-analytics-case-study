# Azure Sales Analytics Case Study
Commercial data analytics case study by Mahmoud Sweilem, beauty brand and distribution consultant with 20 years in professional haircare in Egypt.
## Business problem
Distributors and salon-channel brands need reliable views of sales by account, product, region, and reorder cycle to decide where to invest training, samples, and commercial offers.
## Azure approach
- Azure Data Lake Storage Gen2 for raw and curated sales/distributor data zones
- Azure Synapse Analytics for SQL-based analysis and reporting models
- Python and SQL for data cleaning, validation, and KPI preparation
- Data quality checks for missing accounts, duplicate orders, and inconsistent product codes
## KPIs
Sales by salon/account, product mix, reorder interval, inactive accounts, regional performance, and launch sell-through.
## Background
DEPI AI & Data Engineering program (2026), Azure Data Lake Storage Gen2 and Synapse Analytics projects, Oracle AI for You. Commercial background: Keune brand management at Alsagheer Group, 30%+ portfolio growth, training 200+ reps/stylists, independent distribution serving 40 salons.
## Note
This repository documents the analytics approach and case-study structure. Client data is not published.
## Architecture

Sales data typically arrives from several operational sources (POS exports,
Excel files from distributors/reps, and ERP extracts). The case-study
architecture lands that data in Azure Data Lake Storage Gen2 using a
medallion layout (bronze / silver / gold), models it in Azure Synapse
Analytics, and serves KPIs to Power BI:

```mermaid
flowchart LR
    POS[POS exports] --> BRONZE
    XLS[Excel files] --> BRONZE
    ERP[ERP extracts] --> BRONZE
    subgraph ADLS[Azure Data Lake Storage Gen2]
        BRONZE[Bronze<br/>raw, as received] --> SILVER[Silver<br/>cleaned, validated, conformed]
        SILVER --> GOLD[Gold<br/>KPI-ready tables]
    end
    GOLD --> SYN[Azure Synapse Analytics<br/>SQL models and KPI queries]
    SYN --> PBI[Power BI<br/>dashboards and reports]
```

- **Bronze** — raw files exactly as received from POS, Excel, or ERP sources.
- **Silver** — cleaned and validated data: consistent salon/product codes,
  deduplicated orders, parsed dates, checked amounts (see
  `python/sales_data_validation.py`).
- **Gold** — KPI-ready tables (e.g. `sales_orders`, `salons`, `products`)
  consumed by Synapse SQL and Power BI.

## Salon-channel KPIs

The sample queries in `sql/salon_sales_kpis.sql` cover:

1. **Monthly sales by salon and brand** — orders, units, and net sales per
   month, salon, and brand.
2. **Repeat order rate** — share of ordering salons with two or more orders
   in the period (retention signal).
3. **Average order value (AOV)** — net sales divided by distinct orders,
   by territory.
4. **Inactive salons (60 days)** — active salons with no order in the last
   60 days, for reactivation follow-up.
5. **Top SKUs** — best-selling products by net sales, with units and the
   number of salons buying each SKU.
6. **Territory performance** — sales, orders, ordering salons, AOV, and
   sales per salon by territory.

## Repository structure

```text
azure-sales-analytics-case-study/
|-- README.md
|-- sql/
|   `-- salon_sales_kpis.sql        # Synapse-compatible salon-channel KPI queries
`-- python/
    `-- sales_data_validation.py    # pandas data-quality validation for sales extracts
```

## Sample code note

The SQL and Python in this repository are **sample code written for this
case study**. They use a generic, illustrative schema (`sales_orders`,
`salons`, `products`) and contain **no client data**, no real company
table names, and no production credentials. Adapt the table and column
names to your own gold-layer model before running them.
