-- Business KPI and insight queries for MySQL 8.0+.
USE ecommerce_analytics;

-- 1. Monthly revenue, prior-month revenue, MoM change, and growth rate.
WITH monthly_revenue AS (
    SELECT
        DATE_FORMAT(Order_Date, '%Y-%m-01') AS month_start,
        SUM(Total_Revenue) AS revenue
    FROM ecommerce_clean
    GROUP BY DATE_FORMAT(Order_Date, '%Y-%m-01')
),
with_lag AS (
    SELECT
        month_start,
        revenue,
        LAG(revenue) OVER (ORDER BY month_start) AS prior_month_revenue
    FROM monthly_revenue
)
SELECT
    month_start,
    ROUND(revenue, 2) AS revenue,
    ROUND(prior_month_revenue, 2) AS prior_month_revenue,
    ROUND(revenue - prior_month_revenue, 2) AS revenue_change,
    ROUND(100 * (revenue - prior_month_revenue) / NULLIF(prior_month_revenue, 0), 2) AS mom_growth_pct
FROM with_lag
ORDER BY month_start;

-- 2. Rank sub-categories within profitable and loss-making groups.
WITH subcategory_profit AS (
    SELECT
        Category,
        Sub_Category,
        SUM(Total_Revenue) AS revenue,
        SUM(Total_Cost) AS cost,
        SUM(Net_Profit) AS net_profit,
        AVG(Discount) AS avg_discount,
        SUM(CASE WHEN Order_Status = 'Completed' THEN 1 ELSE 0 END) AS completed_orders
    FROM ecommerce_clean
    GROUP BY Category, Sub_Category
),
ranked AS (
    SELECT
        *,
        RANK() OVER (PARTITION BY CASE WHEN net_profit >= 0 THEN 'Profit' ELSE 'Loss' END
                     ORDER BY ABS(net_profit) DESC) AS performance_rank,
        CASE WHEN net_profit >= 0 THEN 'Profitable' ELSE 'Loss-making' END AS profit_group
    FROM subcategory_profit
)
SELECT Category, Sub_Category, profit_group, performance_rank,
       ROUND(revenue, 2) AS revenue,
       ROUND(net_profit, 2) AS net_profit,
       ROUND(100 * avg_discount, 2) AS avg_discount_pct,
       completed_orders
FROM ranked
WHERE (profit_group = 'Profitable' AND performance_rank <= 5)
   OR (profit_group = 'Loss-making' AND performance_rank <= 5)
ORDER BY profit_group, performance_rank;

-- 3. Repeat purchase / retention by customer segment.
WITH customer_orders AS (
    SELECT Customer_ID, Customer_Segment, COUNT(DISTINCT Order_ID) AS order_count
    FROM ecommerce_clean
    WHERE Order_Status = 'Completed'
    GROUP BY Customer_ID, Customer_Segment
)
SELECT
    s.Customer_Segment,
    COUNT(*) AS purchasing_customers,
    SUM(CASE WHEN s.order_count >= 2 THEN 1 ELSE 0 END) AS repeat_customers,
    ROUND(100 * SUM(CASE WHEN s.order_count >= 2 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 2)
        AS repeat_purchase_rate_pct,
    ROUND(AVG(s.order_count), 2) AS avg_completed_orders_per_customer,
    ROUND(AVG(CASE WHEN s.order_count >= 2 THEN s.order_count END), 2)
        AS avg_orders_among_repeat_customers
FROM customer_orders AS s
GROUP BY s.Customer_Segment
ORDER BY repeat_purchase_rate_pct DESC;

-- 4. Return rate by region and category. Unknown is retained as a visible bucket.
SELECT
    Region,
    Category,
    COUNT(*) AS total_orders,
    SUM(Order_Status = 'Returned') AS returned_orders,
    ROUND(100 * SUM(Order_Status = 'Returned') / NULLIF(COUNT(*), 0), 2) AS return_rate_pct
FROM ecommerce_clean
GROUP BY Region, Category
ORDER BY return_rate_pct DESC, total_orders DESC;

-- 5. Compare profit margin by discount band and sub-category (completed orders only).
WITH banded_orders AS (
    SELECT
        *,
        CASE
            WHEN Discount <= 0.10 THEN '00-10%'
            WHEN Discount <= 0.20 THEN '10-20%'
            WHEN Discount <= 0.30 THEN '20-30%'
            ELSE '30%+'
        END AS discount_band
    FROM ecommerce_clean
    WHERE Order_Status = 'Completed'
),
discount_performance AS (
    SELECT
        Category,
        Sub_Category,
        discount_band,
        COUNT(*) AS completed_orders,
        AVG(Discount) AS avg_discount,
        SUM(Total_Revenue) AS revenue,
        SUM(Net_Profit) AS net_profit
    FROM banded_orders
    GROUP BY Category, Sub_Category, discount_band
)
SELECT
    Category,
    Sub_Category,
    discount_band,
    completed_orders,
    ROUND(100 * avg_discount, 2) AS avg_discount_pct,
    ROUND(revenue, 2) AS revenue,
    ROUND(net_profit, 2) AS net_profit,
    ROUND(100 * net_profit / NULLIF(revenue, 0), 2) AS profit_margin_pct,
    RANK() OVER (PARTITION BY discount_band ORDER BY net_profit / NULLIF(revenue, 0))
        AS lowest_margin_rank_in_band,
    CASE
        WHEN avg_discount >= 0.30 AND net_profit <= 0 THEN 'Urgent: high discount and loss'
        WHEN avg_discount >= 0.30 THEN 'Review: 30%+ discount'
        WHEN avg_discount >= 0.20 AND net_profit / NULLIF(revenue, 0) < 0.20
            THEN 'Review: discount pressure'
        WHEN net_profit < 0 THEN 'Review: negative profit'
        ELSE 'Healthy'
    END AS margin_risk
FROM discount_performance
ORDER BY discount_band, profit_margin_pct;

-- 6. Customer lifetime value proxy and segment rank.
WITH customer_value AS (
    SELECT
        Customer_ID,
        MAX(Customer_Segment) AS Customer_Segment,
        COUNT(DISTINCT Order_ID) AS completed_orders,
        SUM(Total_Revenue) AS lifetime_revenue,
        SUM(Net_Profit) AS lifetime_profit
    FROM ecommerce_clean
    WHERE Order_Status = 'Completed'
    GROUP BY Customer_ID
)
SELECT
    Customer_ID,
    Customer_Segment,
    completed_orders,
    ROUND(lifetime_revenue, 2) AS lifetime_revenue,
    ROUND(lifetime_profit, 2) AS lifetime_profit,
    RANK() OVER (PARTITION BY Customer_Segment ORDER BY lifetime_revenue DESC) AS segment_revenue_rank
FROM customer_value
ORDER BY Customer_Segment, segment_revenue_rank
LIMIT 100;

-- 7. Regional sales/profit performance, share of revenue, and cumulative revenue.
WITH regional AS (
    SELECT Region, SUM(Total_Revenue) AS revenue, SUM(Net_Profit) AS profit
    FROM ecommerce_clean
    GROUP BY Region
)
SELECT
    Region,
    ROUND(revenue, 2) AS revenue,
    ROUND(profit, 2) AS net_profit,
    ROUND(100 * revenue / NULLIF(SUM(revenue) OVER (), 0), 2) AS revenue_share_pct,
    ROUND(SUM(revenue) OVER (ORDER BY revenue DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2)
        AS cumulative_revenue
FROM regional
ORDER BY revenue DESC;

-- 8. Category sales and profit mix, ranked by sales.
WITH category_summary AS (
    SELECT Category, SUM(Total_Revenue) AS revenue, SUM(Net_Profit) AS profit
    FROM ecommerce_clean
    GROUP BY Category
)
SELECT
    Category,
    ROUND(revenue, 2) AS revenue,
    ROUND(profit, 2) AS net_profit,
    ROUND(100 * profit / NULLIF(revenue, 0), 2) AS profit_margin_pct,
    ROUND(100 * revenue / NULLIF(SUM(revenue) OVER (), 0), 2) AS revenue_mix_pct,
    RANK() OVER (ORDER BY revenue DESC) AS revenue_rank
FROM category_summary
ORDER BY revenue_rank;

-- 9. Order-status mix by customer segment, using conditional aggregation.
SELECT
    Customer_Segment,
    COUNT(*) AS all_orders,
    SUM(Order_Status = 'Completed') AS completed_orders,
    SUM(Order_Status = 'Returned') AS returned_orders,
    SUM(Order_Status = 'Cancelled') AS cancelled_orders,
    ROUND(100 * SUM(Order_Status = 'Returned') / NULLIF(COUNT(*), 0), 2) AS return_rate_pct,
    ROUND(100 * SUM(Order_Status = 'Cancelled') / NULLIF(COUNT(*), 0), 2) AS cancellation_rate_pct
FROM ecommerce_clean
GROUP BY Customer_Segment
ORDER BY return_rate_pct DESC;

-- 10. Monthly running revenue and profit, with prior-period profit comparison.
WITH monthly AS (
    SELECT
        DATE_FORMAT(Order_Date, '%Y-%m-01') AS month_start,
        SUM(Total_Revenue) AS revenue,
        SUM(Net_Profit) AS profit
    FROM ecommerce_clean
    GROUP BY DATE_FORMAT(Order_Date, '%Y-%m-01')
)
SELECT
    month_start,
    ROUND(revenue, 2) AS revenue,
    ROUND(profit, 2) AS net_profit,
    ROUND(SUM(revenue) OVER (ORDER BY month_start ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2)
        AS running_revenue,
    ROUND(SUM(profit) OVER (ORDER BY month_start ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2)
        AS running_profit,
    ROUND(profit - LAG(profit) OVER (ORDER BY month_start), 2) AS profit_change_vs_prior_month
FROM monthly
ORDER BY month_start;
