-- E-Commerce Retail Sales, Profitability & Retention Analysis
-- Target: MySQL 8.0+ (CTEs and window functions are required).
-- Assumption: product cost is estimated as a category-specific share of unit price.

CREATE DATABASE IF NOT EXISTS ecommerce_analytics;
USE ecommerce_analytics;

-- Import the CSV into this all-text staging table before running the transformation.
DROP TABLE IF EXISTS ecommerce_raw;
CREATE TABLE ecommerce_raw (
    Order_ID          VARCHAR(30),
    Order_Date        VARCHAR(40),
    Customer_ID       VARCHAR(30),
    Customer_Segment  VARCHAR(50),
    Region            VARCHAR(50),
    Category          VARCHAR(80),
    Sub_Category      VARCHAR(100),
    Product_Name      VARCHAR(150),
    Quantity          VARCHAR(30),
    Unit_Price        VARCHAR(40),
    Discount          VARCHAR(40),
    Shipping_Cost     VARCHAR(40),
    Order_Status      VARCHAR(30)
);

-- In MySQL Workbench, use Table Data Import Wizard on ecommerce_raw, or run LOAD DATA
-- LOCAL INFILE after enabling local_infile in both the server and client.
-- Execution order: run through CREATE TABLE ecommerce_raw, import the CSV, then
-- execute the remaining statements starting at "Clean order-level fact table".
-- Replace the path with the absolute path to ecommerce_raw_data.csv.
-- LOAD DATA LOCAL INFILE 'D:/path/to/ecommerce_raw_data.csv'
-- INTO TABLE ecommerce_raw
-- CHARACTER SET utf8mb4
-- FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
-- LINES TERMINATED BY '\n'
-- IGNORE 1 LINES
-- (Order_ID, Order_Date, Customer_ID, Customer_Segment, Region, Category,
--  Sub_Category, Product_Name, Quantity, Unit_Price, Discount, Shipping_Cost,
--  Order_Status);

-- Clean order-level fact table. A row is an order/product line; exact duplicate
-- source rows are removed by comparing all imported business columns.
DROP TABLE IF EXISTS ecommerce_clean;
CREATE TABLE ecommerce_clean (
    Order_ID          VARCHAR(30) NOT NULL,
    Order_Date        DATE NOT NULL,
    Customer_ID       VARCHAR(30) NOT NULL,
    Customer_Segment  VARCHAR(50) NOT NULL,
    Region            VARCHAR(50) NOT NULL,
    Category          VARCHAR(80) NOT NULL,
    Sub_Category      VARCHAR(100) NOT NULL,
    Product_Name      VARCHAR(150) NOT NULL,
    Quantity          INT NOT NULL,
    Unit_Price        DECIMAL(10, 2) NOT NULL,
    Discount          DECIMAL(6, 4) NOT NULL,
    Shipping_Cost     DECIMAL(10, 2) NOT NULL,
    Order_Status      ENUM('Completed', 'Returned', 'Cancelled') NOT NULL,
    Total_Revenue     DECIMAL(12, 2) NOT NULL,
    Total_Cost        DECIMAL(12, 2) NOT NULL,
    Net_Profit        DECIMAL(12, 2) NOT NULL,
    PRIMARY KEY (Order_ID),
    INDEX idx_clean_order_date (Order_Date),
    INDEX idx_clean_customer (Customer_ID),
    INDEX idx_clean_category (Category, Sub_Category)
);

INSERT INTO ecommerce_clean (
    Order_ID, Order_Date, Customer_ID, Customer_Segment, Region, Category,
    Sub_Category, Product_Name, Quantity, Unit_Price, Discount, Shipping_Cost,
    Order_Status, Total_Revenue, Total_Cost, Net_Profit
)
WITH ranked_source AS (
    SELECT
        r.*,
        ROW_NUMBER() OVER (
            PARTITION BY Order_ID, Order_Date, Customer_ID, Customer_Segment,
                         Region, Category, Sub_Category, Product_Name, Quantity,
                         Unit_Price, Discount, Shipping_Cost, Order_Status
            ORDER BY Order_ID
        ) AS duplicate_rank
    FROM ecommerce_raw AS r
),
parsed_source AS (
    SELECT
        Order_ID,
        COALESCE(
            STR_TO_DATE(TRIM(Order_Date), '%Y-%m-%d'),
            STR_TO_DATE(TRIM(Order_Date), '%m/%d/%Y'),
            STR_TO_DATE(TRIM(Order_Date), '%d-%b-%Y'),
            STR_TO_DATE(TRIM(Order_Date), '%Y/%m/%d')
        ) AS parsed_order_date,
        Customer_ID,
        COALESCE(NULLIF(TRIM(Customer_Segment), ''), 'Unknown') AS Customer_Segment,
        COALESCE(NULLIF(TRIM(Region), ''), 'Unknown') AS Region,
        COALESCE(NULLIF(TRIM(Category), ''), 'Unknown') AS Category,
        COALESCE(NULLIF(TRIM(Sub_Category), ''), 'Unknown') AS Sub_Category,
        COALESCE(NULLIF(TRIM(Product_Name), ''), 'Unknown') AS Product_Name,
        CAST(NULLIF(TRIM(Quantity), '') AS UNSIGNED) AS Quantity,
        CAST(NULLIF(TRIM(Unit_Price), '') AS DECIMAL(10, 2)) AS Unit_Price,
        LEAST(1.0, GREATEST(0.0, COALESCE(
            CAST(NULLIF(TRIM(Discount), '') AS DECIMAL(6, 4)), 0
        ))) AS Discount,
        CAST(NULLIF(TRIM(Shipping_Cost), '') AS DECIMAL(10, 2)) AS Shipping_Cost,
        CASE
            WHEN LOWER(TRIM(Order_Status)) = 'completed' THEN 'Completed'
            WHEN LOWER(TRIM(Order_Status)) = 'returned' THEN 'Returned'
            WHEN LOWER(TRIM(Order_Status)) = 'cancelled' THEN 'Cancelled'
            ELSE NULL
        END AS Order_Status
    FROM ranked_source
    WHERE duplicate_rank = 1
),
valid_source AS (
    SELECT *
    FROM parsed_source
    WHERE parsed_order_date IS NOT NULL
      AND NULLIF(TRIM(Customer_ID), '') IS NOT NULL
      AND Quantity > 0
      AND Unit_Price >= 0
      AND Shipping_Cost >= 0
      AND Order_Status IS NOT NULL
),
costed_source AS (
    SELECT
        *,
        CASE Category
            WHEN 'Electronics' THEN 0.62
            WHEN 'Home & Kitchen' THEN 0.48
            WHEN 'Apparel' THEN 0.42
            WHEN 'Beauty' THEN 0.35
            WHEN 'Sports & Outdoors' THEN 0.50
            ELSE 0.50
        END AS estimated_cogs_rate
    FROM valid_source
)
SELECT
    Order_ID,
    parsed_order_date,
    Customer_ID,
    Customer_Segment,
    Region,
    Category,
    Sub_Category,
    Product_Name,
    Quantity,
    Unit_Price,
    Discount,
    Shipping_Cost,
    Order_Status,
    ROUND(CASE WHEN Order_Status = 'Completed'
        THEN Quantity * Unit_Price * (1 - Discount) ELSE 0 END, 2) AS Total_Revenue,
    ROUND(CASE WHEN Order_Status IN ('Completed', 'Returned')
        THEN Quantity * Unit_Price * estimated_cogs_rate + Shipping_Cost ELSE 0 END, 2) AS Total_Cost,
    ROUND(
        CASE WHEN Order_Status = 'Completed'
            THEN Quantity * Unit_Price * (1 - Discount) ELSE 0 END
        - CASE WHEN Order_Status IN ('Completed', 'Returned')
            THEN Quantity * Unit_Price * estimated_cogs_rate + Shipping_Cost ELSE 0 END,
        2
    ) AS Net_Profit
FROM costed_source;

-- Sanity checks: counts, date parse failures (should be zero), and NULL checks.
SELECT
    (SELECT COUNT(*) FROM ecommerce_raw) AS raw_rows,
    (SELECT COUNT(*) FROM ecommerce_clean) AS clean_rows,
    (SELECT COUNT(DISTINCT Order_ID) FROM ecommerce_clean) AS unique_orders;

SELECT
    SUM(Order_Date IS NULL) AS null_order_dates,
    SUM(Region = 'Unknown') AS unknown_regions,
    SUM(Discount = 0) AS zero_or_imputed_discounts,
    SUM(Total_Revenue < 0) AS negative_revenue_rows
FROM ecommerce_clean;
