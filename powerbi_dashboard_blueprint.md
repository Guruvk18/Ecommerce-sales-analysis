# Power BI dashboard blueprint

Build a two-page report from the SQL `ecommerce_clean` table. Treat each record as an order/product line. Use `Order_Date` as the active date field and create a marked date table for reliable time intelligence.

## Model setup

1. Import the cleaned SQL table and verify `Order_Date` is Date, `Quantity` is Whole Number, and monetary fields are Decimal/Currency.
2. Create a calendar table and mark it as the model's date table:

```DAX
Date =
ADDCOLUMNS (
    CALENDAR ( MIN ( ecommerce_clean[Order_Date] ), MAX ( ecommerce_clean[Order_Date] ) ),
    "Year", YEAR ( [Date] ),
    "Month No", MONTH ( [Date] ),
    "Month", FORMAT ( [Date], "MMM" ),
    "Year-Month", FORMAT ( [Date], "YYYY-MM" ),
    "Month Start", DATE ( YEAR ( [Date] ), MONTH ( [Date] ), 1 )
)
```

Sort `Date[Month]` by `Date[Month No]`, `Date[Year-Month]` by `Date[Month Start]`, mark `Date` as the date table, and create a one-to-many relationship from `Date[Date]` to `ecommerce_clean[Order_Date]`.

## Core measures

These measures use SQL's stored order-level calculations. Returned orders have zero revenue and negative estimated cost/profit; cancelled orders have zero revenue and cost.

```DAX
Total Revenue =
SUM ( ecommerce_clean[Total_Revenue] )

Net Profit =
SUM ( ecommerce_clean[Net_Profit] )

Profit Margin % =
DIVIDE ( [Net Profit], [Total Revenue], 0 )

Return Rate % =
DIVIDE (
    CALCULATE (
        DISTINCTCOUNT ( ecommerce_clean[Order_ID] ),
        REMOVEFILTERS ( ecommerce_clean[Order_Status] ),
        ecommerce_clean[Order_Status] = "Returned"
    ),
    CALCULATE (
        DISTINCTCOUNT ( ecommerce_clean[Order_ID] ),
        REMOVEFILTERS ( ecommerce_clean[Order_Status] )
    ),
    0
)

Revenue Previous Month =
CALCULATE ( [Total Revenue], DATEADD ( 'Date'[Date], -1, MONTH ) )

MoM Growth % =
DIVIDE (
    [Total Revenue] - [Revenue Previous Month],
    [Revenue Previous Month],
    0
)

Completed Orders =
CALCULATE (
    DISTINCTCOUNT ( ecommerce_clean[Order_ID] ),
    ecommerce_clean[Order_Status] = "Completed"
)

Returned Orders =
CALCULATE (
    DISTINCTCOUNT ( ecommerce_clean[Order_ID] ),
    ecommerce_clean[Order_Status] = "Returned"
)
```

Format Revenue and Profit as currency; format Margin, Return Rate, and MoM Growth as percentages. To show MoM growth only when a prior month exists, replace the final `0` with `BLANK()` in the `DIVIDE` denominator fallback.

## Shared interaction design

- Canvas: 16:9 widescreen, light warm-gray background (`#F4F6FA`), white cards, navy text, teal accent, green for positive, coral for negative.
- Header: project title at left; page navigation buttons/bookmarks at right.
- Slicers in a compact top row: Year/Month, Region, Customer Segment, Category, and Order Status. Use dropdowns for Category and Segment; use a date range slicer for Order Date.
- Enable cross-filtering. Keep the return-focused page's slicers synced with Page 1 where appropriate. Add a **Reset filters** bookmark.
- Use concise titles, consistent units, and informative tooltips. Avoid implying that estimated cost is observed accounting COGS.

## Page 1 — Executive Sales & Profit Overview

**Layout (top to bottom):**

1. Header and slicer row (about 18% of page height).
2. Four KPI cards: **Total Revenue**, **Net Profit**, **Profit Margin %**, **MoM Growth %**.
3. Main left visual (about 65% width): line and clustered column chart with `Date[Year-Month]` on axis, Revenue as columns, Profit as line. Sort ascending by Month Start.
4. Main right visual (about 35% width): horizontal bar chart of Revenue by Region, with Profit in tooltip.
5. Bottom left: stacked column chart of Revenue by Category and Customer Segment.
6. Bottom right: donut chart for Order Status mix by distinct Order_ID count; label Completed/Returned/Cancelled and show percentage.

Use conditional formatting on the Net Profit and MoM KPI cards; include Revenue, Profit, Margin, completed-order count, and selected date range in tooltips.

## Page 2 — Product Margin & Return Risk Analysis

**Layout (top to bottom):**

1. Header and synced slicers. Keep Order Status available, but default to all statuses so return rates remain interpretable.
2. Three KPI cards: **Net Profit**, **Profit Margin %**, **Return Rate %**.
3. Main left (about 60% width): scatter chart by Sub_Category; X = average discount, Y = profit margin, bubble size = completed order count, legend = Category. Add constant lines for 20% discount and 0% margin.
4. Main right (about 40% width): bar chart of Return Rate % by Region, with returned-order count in tooltip.
5. Bottom full-width matrix: Category > Sub_Category rows; Revenue, Net Profit, Profit Margin %, Average Discount, Returned Orders, and Return Rate % columns. Apply red/amber/green conditional formatting to margin and return rate.
6. Optional decomposition tree (on a drill-through/detail page if crowded): Net Profit broken down by Category, Sub_Category, Region, and Segment.

Add drill-through from sub-category charts to a detail page (product, segment, region, order count, discount, and return rate). Use tooltips to flag that cost rates are category-level estimates.

## Validation before publishing

Compare Power BI totals against the `ecommerce_clean` SQL table for the same filter context. Verify returned-order count and total-order denominator, check that date navigation includes prior-month context, and confirm the MoM measure is blank/zero as intended for the first visible month.
