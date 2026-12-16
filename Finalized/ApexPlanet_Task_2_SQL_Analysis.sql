/*
APEX PLANET INTERNSHIP - TASK 2
Exploratory Data Analysis (EDA) and SQL Business Analysis

Database: apex_planet
Analysis table: cleaned
Source of analytical results: ApexPlanet_Cleaned_Dataset.csv (1,000 rows x 17 columns)

IMPORTANT:
- This is a read-only analysis script. It does not INSERT, UPDATE, DELETE, DROP, or ALTER data.
- Run the queries in MySQL Workbench after the Task 1 cleaned table has been created.
- This project uses the single cleaned table available from Task 1.
- No dimension/lookup tables or documented foreign-key relationships were supplied, so no artificial JOINs are introduced.
- Results shown in the accompanying workbook/report were calculated independently from the supplied cleaned CSV.
  They have NOT been executed against your local MySQL server.
*/

USE apex_planet;

-- =========================================================
-- SECTION 1: DATABASE AND TABLE VERIFICATION
-- =========================================================

-- Confirm the active database.
SELECT DATABASE() AS current_database;

-- Inspect available tables. The Task 1 workflow created raw and cleaned.
SHOW TABLES;

-- Confirm the cleaned table structure.
DESCRIBE cleaned;

-- Display a small sample without changing the table.
SELECT *
FROM cleaned
ORDER BY Record_ID
LIMIT 10;


-- =========================================================
-- SECTION 2: DATASET OVERVIEW
-- =========================================================

-- Row count, distinct customer/order identifiers, product and category counts.
SELECT
    COUNT(*) AS sales_records,
    COUNT(DISTINCT Record_ID) AS distinct_record_ids,
    COUNT(DISTINCT Order_ID) AS distinct_order_ids,
    COUNT(DISTINCT Customer_ID) AS unique_customers,
    COUNT(DISTINCT Product) AS unique_products,
    COUNT(DISTINCT Category) AS unique_categories,
    COUNT(DISTINCT City) AS city_values_including_unknown,
    MIN(Order_Date) AS first_order_date,
    MAX(Order_Date) AS latest_order_date
FROM cleaned;

-- Core business metrics. "Sales records" is used instead of "orders"
-- because Order_ID is repeated in the provided dataset.
SELECT
    COUNT(*) AS sales_records,
    ROUND(SUM(Total_Sales), 2) AS total_sales_value,
    SUM(Quantity) AS total_units_sold,
    ROUND(AVG(Total_Sales), 2) AS average_sales_per_record,
    ROUND(AVG(Unit_Price), 2) AS average_unit_price,
    ROUND(AVG(Age), 2) AS average_customer_age
FROM cleaned;


-- =========================================================
-- SECTION 3: DESCRIPTIVE STATISTICS
-- =========================================================

-- Summary statistics for the four substantive numeric measures.
-- Record_ID is an identifier; Order_Year and Order_Month are date components,
-- so they are not treated as business measures.
SELECT 'Age' AS column_name,
       COUNT(Age) AS non_null_count,
       ROUND(AVG(Age), 2) AS mean_value,
       MIN(Age) AS min_value,
       MAX(Age) AS max_value,
       ROUND(STDDEV_SAMP(Age), 2) AS sample_std_dev,
       ROUND(VAR_SAMP(Age), 2) AS sample_variance
FROM cleaned
UNION ALL
SELECT 'Quantity', COUNT(Quantity), ROUND(AVG(Quantity), 2),
       MIN(Quantity), MAX(Quantity),
       ROUND(STDDEV_SAMP(Quantity), 2), ROUND(VAR_SAMP(Quantity), 2)
FROM cleaned
UNION ALL
SELECT 'Unit_Price', COUNT(Unit_Price), ROUND(AVG(Unit_Price), 2),
       MIN(Unit_Price), MAX(Unit_Price),
       ROUND(STDDEV_SAMP(Unit_Price), 2), ROUND(VAR_SAMP(Unit_Price), 2)
FROM cleaned
UNION ALL
SELECT 'Total_Sales', COUNT(Total_Sales), ROUND(AVG(Total_Sales), 2),
       MIN(Total_Sales), MAX(Total_Sales),
       ROUND(STDDEV_SAMP(Total_Sales), 2), ROUND(VAR_SAMP(Total_Sales), 2)
FROM cleaned;

-- Median and linearly interpolated Q1/Q3 for numeric measures.
-- Uses ROW_NUMBER() rather than PERCENTILE_CONT for MySQL 8.0 compatibility.
WITH values_long AS (
    SELECT 'Age' AS measure_name, Age AS measure_value
    FROM cleaned WHERE Age IS NOT NULL
    UNION ALL
    SELECT 'Quantity', Quantity FROM cleaned WHERE Quantity IS NOT NULL
    UNION ALL
    SELECT 'Unit_Price', Unit_Price FROM cleaned WHERE Unit_Price IS NOT NULL
    UNION ALL
    SELECT 'Total_Sales', Total_Sales FROM cleaned WHERE Total_Sales IS NOT NULL
),
ranked_values AS (
    SELECT
        measure_name,
        measure_value,
        ROW_NUMBER() OVER (
            PARTITION BY measure_name ORDER BY measure_value
        ) AS rn,
        COUNT(*) OVER (PARTITION BY measure_name) AS n
    FROM values_long
),
positions AS (
    SELECT
        measure_name,
        MAX(n) AS n,
        1 + (MAX(n) - 1) * 0.25 AS q1_pos,
        1 + (MAX(n) - 1) * 0.50 AS median_pos,
        1 + (MAX(n) - 1) * 0.75 AS q3_pos
    FROM ranked_values
    GROUP BY measure_name
)
SELECT
    p.measure_name,
    ROUND(
        (SELECT r.measure_value FROM ranked_values r
         WHERE r.measure_name = p.measure_name AND r.rn = FLOOR(p.q1_pos))
        + (p.q1_pos - FLOOR(p.q1_pos)) *
        ((SELECT r.measure_value FROM ranked_values r
          WHERE r.measure_name = p.measure_name AND r.rn = CEIL(p.q1_pos))
         - (SELECT r.measure_value FROM ranked_values r
            WHERE r.measure_name = p.measure_name AND r.rn = FLOOR(p.q1_pos))),
        2
    ) AS q1,
    ROUND(
        (SELECT r.measure_value FROM ranked_values r
         WHERE r.measure_name = p.measure_name AND r.rn = FLOOR(p.median_pos))
        + (p.median_pos - FLOOR(p.median_pos)) *
        ((SELECT r.measure_value FROM ranked_values r
          WHERE r.measure_name = p.measure_name AND r.rn = CEIL(p.median_pos))
         - (SELECT r.measure_value FROM ranked_values r
            WHERE r.measure_name = p.measure_name AND r.rn = FLOOR(p.median_pos))),
        2
    ) AS median_value,
    ROUND(
        (SELECT r.measure_value FROM ranked_values r
         WHERE r.measure_name = p.measure_name AND r.rn = FLOOR(p.q3_pos))
        + (p.q3_pos - FLOOR(p.q3_pos)) *
        ((SELECT r.measure_value FROM ranked_values r
          WHERE r.measure_name = p.measure_name AND r.rn = CEIL(p.q3_pos))
         - (SELECT r.measure_value FROM ranked_values r
          WHERE r.measure_name = p.measure_name AND r.rn = FLOOR(p.q3_pos))),
        2
    ) AS q3,
    ROUND(
        (
          (SELECT r.measure_value FROM ranked_values r
           WHERE r.measure_name = p.measure_name AND r.rn = FLOOR(p.q3_pos))
          + (p.q3_pos - FLOOR(p.q3_pos)) *
          ((SELECT r.measure_value FROM ranked_values r
            WHERE r.measure_name = p.measure_name AND r.rn = CEIL(p.q3_pos))
           - (SELECT r.measure_value FROM ranked_values r
              WHERE r.measure_name = p.measure_name AND r.rn = FLOOR(p.q3_pos)))
        )
        -
        (
          (SELECT r.measure_value FROM ranked_values r
           WHERE r.measure_name = p.measure_name AND r.rn = FLOOR(p.q1_pos))
          + (p.q1_pos - FLOOR(p.q1_pos)) *
          ((SELECT r.measure_value FROM ranked_values r
            WHERE r.measure_name = p.measure_name AND r.rn = CEIL(p.q1_pos))
           - (SELECT r.measure_value FROM ranked_values r
              WHERE r.measure_name = p.measure_name AND r.rn = FLOOR(p.q1_pos)))
        ),
        2
    ) AS iqr
FROM positions p
ORDER BY p.measure_name;

-- =========================================================
-- SECTION 4: CATEGORICAL ANALYSIS
-- =========================================================

-- Frequency and percentage distribution for all major categorical fields.
WITH category_counts AS (
    SELECT 'Gender' AS field_name, Gender AS category_value, COUNT(*) AS record_count
    FROM cleaned GROUP BY Gender
    UNION ALL
    SELECT 'City', City, COUNT(*) FROM cleaned GROUP BY City
    UNION ALL
    SELECT 'Product', Product, COUNT(*) FROM cleaned GROUP BY Product
    UNION ALL
    SELECT 'Category', Category, COUNT(*) FROM cleaned GROUP BY Category
)
SELECT
    field_name,
    category_value,
    record_count,
    ROUND(100.0 * record_count /
          SUM(record_count) OVER (PARTITION BY field_name), 2) AS percentage
FROM category_counts
ORDER BY field_name, record_count DESC, category_value;

-- Check the two Task 1 status flags.
SELECT
    Order_ID_Duplicate_Flag,
    COUNT(*) AS records,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM cleaned), 2) AS percentage
FROM cleaned
GROUP BY Order_ID_Duplicate_Flag;

SELECT
    Age_Missing_Flag,
    COUNT(*) AS records,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM cleaned), 2) AS percentage
FROM cleaned
GROUP BY Age_Missing_Flag;


-- =========================================================
-- SECTION 5: BUSINESS QUESTION 1
-- Top 5 products by sales value in the latest six-month window
-- =========================================================

-- The window is based on the latest Order_Date in the table.
-- For this dataset, MAX(Order_Date) = 2026-01-01 and the start date = 2025-07-01.
WITH date_window AS (
    SELECT
        MAX(Order_Date) AS end_date,
        DATE_SUB(MAX(Order_Date), INTERVAL 6 MONTH) AS start_date
    FROM cleaned
)
SELECT
    c.Product,
    ROUND(SUM(c.Total_Sales), 2) AS total_revenue,
    COUNT(*) AS sales_records,
    SUM(c.Quantity) AS units_sold
FROM cleaned c
CROSS JOIN date_window w
WHERE c.Order_Date BETWEEN w.start_date AND w.end_date
GROUP BY c.Product
ORDER BY total_revenue DESC
LIMIT 5;


-- =========================================================
-- SECTION 6: BUSINESS QUESTION 2
-- Month-by-month sales value and sales activity
-- =========================================================

SELECT
    DATE_FORMAT(Order_Date, '%Y-%m') AS sales_month,
    ROUND(SUM(Total_Sales), 2) AS total_sales_value,
    COUNT(*) AS sales_records,
    SUM(Quantity) AS units_sold
FROM cleaned
GROUP BY DATE_FORMAT(Order_Date, '%Y-%m')
ORDER BY sales_month;


-- =========================================================
-- SECTION 7: BUSINESS QUESTION 3
-- Category-level performance and contribution
-- =========================================================

SELECT
    Category,
    ROUND(SUM(Total_Sales), 2) AS total_sales_value,
    COUNT(*) AS sales_records,
    SUM(Quantity) AS units_sold,
    ROUND(AVG(Total_Sales), 2) AS average_sales_per_record,
    ROUND(100.0 * SUM(Total_Sales) /
          (SELECT SUM(Total_Sales) FROM cleaned), 2) AS sales_value_share_pct
FROM cleaned
GROUP BY Category
ORDER BY total_sales_value DESC;


-- =========================================================
-- SECTION 8: BUSINESS QUESTION 4
-- City-level sales performance
-- =========================================================

SELECT
    City,
    ROUND(SUM(Total_Sales), 2) AS total_sales_value,
    COUNT(*) AS sales_records,
    COUNT(DISTINCT Customer_ID) AS unique_customers,
    ROUND(100.0 * SUM(Total_Sales) /
          (SELECT SUM(Total_Sales) FROM cleaned), 2) AS sales_value_share_pct
FROM cleaned
GROUP BY City
ORDER BY total_sales_value DESC;


-- =========================================================
-- SECTION 9: BUSINESS QUESTION 5
-- Sales comparison by gender
-- =========================================================

SELECT
    Gender,
    ROUND(SUM(Total_Sales), 2) AS total_sales_value,
    COUNT(*) AS sales_records,
    COUNT(DISTINCT Customer_ID) AS unique_customers,
    ROUND(AVG(Age), 2) AS average_customer_age,
    ROUND(AVG(Total_Sales), 2) AS average_sales_per_record
FROM cleaned
GROUP BY Gender
ORDER BY total_sales_value DESC;


-- =========================================================
-- SECTION 10: BUSINESS QUESTION 6
-- One-time vs repeat customer contribution
-- =========================================================

WITH customer_activity AS (
    SELECT
        Customer_ID,
        COUNT(*) AS sales_records,
        SUM(Total_Sales) AS customer_sales_value
    FROM cleaned
    GROUP BY Customer_ID
),
customer_segments AS (
    SELECT
        CASE
            WHEN sales_records > 1 THEN 'Repeat customer'
            ELSE 'One-time customer'
        END AS customer_segment,
        sales_records,
        customer_sales_value
    FROM customer_activity
)
SELECT
    customer_segment,
    COUNT(*) AS customers,
    SUM(sales_records) AS sales_records,
    ROUND(SUM(customer_sales_value), 2) AS total_sales_value,
    ROUND(100.0 * COUNT(*) /
          (SELECT COUNT(DISTINCT Customer_ID) FROM cleaned), 2) AS customer_share_pct,
    ROUND(100.0 * SUM(customer_sales_value) /
          (SELECT SUM(Total_Sales) FROM cleaned), 2) AS sales_value_share_pct,
    ROUND(AVG(customer_sales_value), 2) AS average_sales_value_per_customer
FROM customer_segments
GROUP BY customer_segment
ORDER BY customer_segment;


-- =========================================================
-- SECTION 11: BUSINESS QUESTION 7
-- Sales value across quantity bands
-- =========================================================

WITH quantity_segments AS (
    SELECT
        CASE
            WHEN Quantity BETWEEN 1 AND 3 THEN '1-3 units'
            WHEN Quantity BETWEEN 4 AND 7 THEN '4-7 units'
            WHEN Quantity BETWEEN 8 AND 10 THEN '8-10 units'
            ELSE 'Outside expected range'
        END AS quantity_band,
        Quantity,
        Total_Sales,
        Record_ID
    FROM cleaned
)
SELECT
    quantity_band,
    COUNT(*) AS sales_records,
    SUM(Quantity) AS units_sold,
    ROUND(SUM(Total_Sales), 2) AS total_sales_value,
    ROUND(AVG(Total_Sales), 2) AS average_sales_per_record
FROM quantity_segments
GROUP BY quantity_band
HAVING COUNT(*) >= 100
ORDER BY FIELD(quantity_band, '1-3 units', '4-7 units', '8-10 units');


-- =========================================================
-- SECTION 12: ADDITIONAL ANALYTICAL CHECKS
-- =========================================================

-- Repeated Order_ID values. This is a data-quality flag, not proof that
-- each repeated row is a duplicate transaction.
SELECT
    Order_ID,
    COUNT(*) AS records_using_order_id,
    COUNT(DISTINCT Customer_ID) AS customers_using_order_id
FROM cleaned
GROUP BY Order_ID
HAVING COUNT(*) > 1
ORDER BY records_using_order_id DESC;

-- Verify the sales arithmetic relationship.
-- Any result row indicates a difference greater than 0.01 dataset units.
SELECT
    Record_ID,
    Order_ID,
    Quantity,
    Unit_Price,
    Total_Sales,
    ROUND(Quantity * Unit_Price, 2) AS recalculated_sales
FROM cleaned
WHERE ABS(Total_Sales - (Quantity * Unit_Price)) > 0.01;

-- Product-category mapping check.
-- A returned row means a product appears under more than one category.
SELECT
    Product,
    COUNT(DISTINCT Category) AS category_count
FROM cleaned
GROUP BY Product
HAVING COUNT(DISTINCT Category) > 1;

-- Confirm that no duplicate Record_ID is present.
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT Record_ID) AS distinct_record_ids
FROM cleaned;

/*
END OF TASK 2 SQL ANALYSIS

Execution note:
Run this file in MySQL Workbench after confirming that apex_planet.cleaned
exists. The accompanying SQL Results workbook shows results calculated
from the supplied CSV, not a transcript of execution in your local server.

Join limitation:
Only the single cleaned table and its columns were supplied for this task.
A multi-table JOIN would require genuine related tables and valid keys;
creating artificial joins would risk misleading counts and revenue.
*/
