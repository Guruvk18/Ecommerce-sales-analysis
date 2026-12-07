# Excel profiling and validation workflow

Use the raw CSV to profile the source before applying the MySQL transformation. Keep a read-only copy of `ecommerce_raw_data.csv`; do not overwrite it with cleaned data.

## 1. Import and profile the raw file

1. In Excel, choose **Data → From Text/CSV**, select `ecommerce_raw_data.csv`, and check that all 13 columns appear in the preview.
2. Select **Transform Data** (Power Query). Set `Order_ID`, `Customer_ID`, and descriptive fields to **Text**. Keep `Order_Date` as **Text** at first because the file deliberately mixes date formats. Set `Quantity` to **Whole Number** and price, discount, and shipping fields to **Decimal Number**. Choose **Using Locale** if your decimal separator differs.
3. Use **View → Column quality**, **Column distribution**, and **Column profile**. Change profiling from the top 1,000 rows to the **entire dataset**.
4. Record row count (5,000 expected), distinct Order_ID count, duplicate count (150 exact duplicate rows expected), null counts for `Discount` and `Region`, and min/max values for numeric fields.
5. Inspect `Order_Date` values. Expected formats include `YYYY-MM-DD`, `M/D/YYYY`, `DD-Mon-YYYY`, and `YYYY/MM/DD`; verify they all represent valid dates before converting.
6. Check categories/statuses, negative or zero quantities/prices, discounts outside 0–1, and unusually high shipping costs. Document exceptions rather than silently deleting valid business cases.

## 2. Build quick PivotTable checks

Load the source to a worksheet or Data Model using **Close & Load**. Select the table and choose **Insert → PivotTable**.

Create these checks:

- **Monthly sales:** Rows = `Order_Date` (convert to a date, then group by Years and Months); Values = Sum of `Quantity`, Count of `Order_ID`. Add `Order_Status` as a filter.
- **Orders by status:** Rows = `Order_Status`; Values = Count of `Order_ID`; show values as **% of Grand Total**.
- **Region/category return mix:** Rows = `Region`, then `Category`; Columns = `Order_Status`; Values = Count of `Order_ID`. The returned share is Returned / all statuses.
- **Discount sanity check:** Rows = `Category`, then `Sub_Category`; Values = Average of `Discount`, Sum of `Unit_Price`, Count of `Order_ID`.
- **Customer frequency:** Rows = `Customer_ID`; Values = Count of `Order_ID`; filter out non-Completed orders before comparing repeat buyers.

Add **Insert → Slicer** for `Customer_Segment`, `Region`, `Category`, and `Order_Status`, and **Insert → Timeline** for the normalized order date. Use **Report Connections** to connect each slicer to all relevant PivotTables.

## 3. Validate cleaned SQL results in Excel

1. Export `ecommerce_clean` from MySQL to CSV, then import it as a separate Excel table. Keep the raw and cleaned tables distinct.
2. Compare raw rows (5,000), distinct exact rows after deduplication (4,850), and cleaned output rows. If output differs from 4,850, inspect parse/quality exclusions in the SQL CTE before continuing.
3. Confirm `Order_ID` is unique, `Order_Date` is a true date, and there are no blank required fields. The cleaned `Region` should include `Unknown` for source blanks; missing discounts should become 0.
4. Add temporary Excel checks: `=IF([@Order_Status]="Completed",[@Quantity]*[@Unit_Price]*(1-[@Discount]),0)` for revenue; `=IF(OR([@Order_Status]="Completed",[@Order_Status]="Returned"),[@Quantity]*[@Unit_Price]*XLOOKUP([@Category],CostRates[Category],CostRates[CostRate])+[@Shipping_Cost],0)` for estimated cost. Use the same category rate table as the SQL script.
5. Check `Net_Profit = Total_Revenue - Total_Cost` for every row and compare PivotTable sums for revenue, cost, profit, returned orders, and order counts by month, region, and category against the SQL exports.
6. Reconcile rounding at the row level (SQL rounds calculated amounts to cents). Totals may vary slightly if Excel rounds only after aggregating; use row-level rounding when checking exact equality.

## 4. Prepare the Power BI handoff

After reconciliation, save a clean export with the SQL column names and types intact. Load the cleaned table—not the messy source—into Power BI. Preserve the raw CSV in the project as the reproducible source and note that product COGS is an estimate, not observed accounting data.
