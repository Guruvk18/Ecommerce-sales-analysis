# E-Commerce Retail Sales, Profitability & Customer Retention

An end-to-end data analyst portfolio project that turns intentionally messy retail order data into a documented, analysis-ready dataset and an interactive two-page dashboard design. The project demonstrates dataset generation, SQL data quality handling, business KPI analysis, Excel reconciliation, and Power BI reporting.

## Business problem

Retail stakeholders need to understand what drives sales and profit, where promotions are eroding margins, which customer segments return to purchase, and whether return risk varies by product category or region. The source contains inconsistent date strings, missing fields, and duplicate records to make data preparation part of the exercise rather than an assumed step.

## Project structure

| File | Purpose |
|---|---|
| `generate_data.py` | Repeatably generates a 5,000-row synthetic order CSV |
| `ecommerce_raw_data.csv` | Messy source data with exact duplicates, missing values, and mixed date formats |
| `01_data_cleaning.sql` | MySQL 8.0 staging, deduplication, normalization, and calculated metrics |
| `02_exploratory_analysis.sql` | Ten business KPI and insight queries |
| `excel_workflow_guide.md` | Excel profiling, PivotTable checks, and SQL reconciliation workflow |
| `powerbi_dashboard_blueprint.md` | Data model, exact DAX measures, and two-page report design |
| `dashboard_mockup.html` | Interactive browser preview of the Power BI visual design |

## Tech stack

- **Python:** pandas and Faker for deterministic synthetic data generation
- **MySQL 8.0+:** staging, cleanup, CTEs, `ROW_NUMBER`, `RANK`, `LAG`, and KPI analysis
- **Microsoft Excel:** source profiling, PivotTables, and independent validation
- **Power BI:** date model, DAX measures, slicers, and executive/product-risk dashboard
- **HTML, CSS, JavaScript, Chart.js:** single-file interactive dashboard mockup

## Quick start

1. Install Python dependencies: `pip install -r requirements.txt`
2. Generate or regenerate the CSV: `python generate_data.py` (optional: `--seed 42` or `--output path.csv`).
3. Create/use the `ecommerce_analytics` database. In `01_data_cleaning.sql`, first execute the database/table setup through `CREATE TABLE ecommerce_raw`; import the CSV into `ecommerce_raw` using its Table Data Import Wizard; then execute the remaining transformation statements. The commented `LOAD DATA LOCAL INFILE` option is available if local file loading is enabled.
4. Run `02_exploratory_analysis.sql` and review the KPI result sets.
5. Follow `excel_workflow_guide.md` to reconcile the SQL export, then build the report using `powerbi_dashboard_blueprint.md`.
6. Open `dashboard_mockup.html` in a browser to preview the page navigation, slicers, KPI cards, and charts. Chart.js is loaded from a CDN, so the browser needs internet access to render charts.

## Data and metric assumptions

- The dataset has **5,000 rows**, including **150 exact duplicate rows** (~3%); 4,850 rows remain after exact-row deduplication.
- Discount and Region have intentionally missing values. The SQL workflow imputes missing discount as 0 and labels missing Region as `Unknown`.
- Dates use multiple text formats and are parsed into a MySQL `DATE`.
- `Total_Revenue` is quantity × unit price after discount for **Completed** orders; Returned and Cancelled revenue is zero.
- Product cost is not supplied. `Total_Cost` estimates category-level COGS plus shipping for Completed and Returned orders; Cancelled orders have zero cost. `Net_Profit = Total_Revenue - Total_Cost`. This is a portfolio modeling assumption, not audited margin data.
- The generated values are synthetic and must not be presented as real company performance.

## Analysis questions

The SQL analysis evaluates monthly revenue and MoM growth, profitable and loss-making sub-categories, customer repeat purchase by segment, return rate by region/category, discount-related margin risk, customer value, regional revenue contribution, category mix, status mix, and monthly running totals.

## Seed-42 baseline findings

These are reproducible descriptive results from the generated synthetic dataset after exact-row deduplication and the documented category cost assumptions. They are illustrative, not claims about a real retailer:

- The 4,850 distinct rows generated **$1.24M in completed-order revenue** and **$338.95K estimated net profit** (27.33% modeled margin).
- Completed-order margin declined from **40.79%** in the 0–10% discount band to **18.97%** at 20–30% discount and **5.44%** above 30% discount. This is the strongest modeled promotion-risk signal.
- **West** had the highest observed return rate among named regions (**9.84%**); **South** was lowest (**7.57%**).
- Repeat purchase among completed-order customers was **86.00% Consumer**, **80.27% Corporate**, and **77.95% Small Business** in this generated sample.

## Resume-ready project bullets

- Built a reproducible Python/pandas/Faker pipeline for **5,000 synthetic orders** and used MySQL 8.0 CTEs/window functions to remove **150 exact duplicates (~3%)**, normalize mixed dates, and handle missing values.
- Developed **10 SQL analyses** for MoM revenue, customer repeat purchase, regional/category returns, and discount-adjusted profitability; quantified a modeled margin decline from **40.79% at ≤10% discount to 5.44% above 30%**.
- Designed a two-page Power BI dashboard with DAX measures for revenue, net profit, margin, returns, and MoM growth, with Excel reconciliation steps documented.
- Measured **$1.24M synthetic completed-order revenue** and **$338.95K estimated profit** using explicit category COGS assumptions; documented the limitations so results are not misrepresented as real company performance.

Use these bullets only with the synthetic-data caveat, and avoid wording that implies realized company savings or revenue impact.

## Limitations and next steps

The data is synthetic; cost rates are assumptions; one row represents one order/product line; no customer demographics beyond segment are present; and the mockup uses illustrative browser-side data rather than querying MySQL. A production extension would ingest observed COGS, returns reasons, acquisition channels, and validated order/customer dimensions.
