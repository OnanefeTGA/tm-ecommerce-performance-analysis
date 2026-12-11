/*
 T&M COMPANY — E-COMMERCE PERFORMANCE DETERIORATION INSPECTION
 Reconstructed MySQL 8 project script
 Analysis: Q1 2026 vs Q2 2026

 IMPORTANT:
 1) Update the CSV paths in the LOAD DATA LOCAL INFILE statements.
 2) This script intentionally keeps raw tables separate from cleaned views.
 3) The cleaning logic removes exact duplicate rows, converts invalid dates to NULL,
    standardizes text fields, and treats non-numeric unit prices as invalid (NULL).
 4) Q1/Q2 performance KPIs use completed orders with valid order dates.
 5) Payment-failure rate uses all valid orders, not only completed orders.
 6) Churn population = customers with a completed order in Q1 2026 who did not
    complete an order in Q2 2026.
*/

CREATE DATABASE IF NOT EXISTS tm_ecommerce_analysis;
USE tm_ecommerce_analysis;

/* ================================================================
   1. RAW TABLES
   ================================================================ */

DROP TABLE IF EXISTS raw_customers;
DROP TABLE IF EXISTS raw_orders;
DROP TABLE IF EXISTS raw_order_items;
DROP TABLE IF EXISTS raw_products;
DROP TABLE IF EXISTS raw_returns;
DROP TABLE IF EXISTS raw_delivery;
DROP TABLE IF EXISTS raw_inventory;

CREATE TABLE raw_customers (
    customer_id VARCHAR(20),
    customer_name VARCHAR(150),
    region VARCHAR(100),
    signup_date VARCHAR(30),
    acquisition_channel VARCHAR(100),
    segment VARCHAR(100),
    email VARCHAR(255)
);

CREATE TABLE raw_orders (
    order_id INT,
    customer_id VARCHAR(20),
    order_date VARCHAR(50),
    status VARCHAR(50),
    payment_method VARCHAR(100),
    sales_channel VARCHAR(100)
);

CREATE TABLE raw_order_items (
    order_id INT,
    product_id INT,
    quantity DECIMAL(18,4),
    unit_price VARCHAR(100),
    discount_rate DECIMAL(10,4)
);

CREATE TABLE raw_products (
    product_id INT,
    product_name VARCHAR(150),
    category VARCHAR(100),
    list_price DECIMAL(18,2),
    status VARCHAR(50)
);

CREATE TABLE raw_returns (
    order_id INT,
    return_date VARCHAR(50),
    reason VARCHAR(100),
    return_status VARCHAR(50),
    refund_rate DECIMAL(10,4)
);

CREATE TABLE raw_delivery (
    order_id INT,
    dispatch_date VARCHAR(50),
    promised_date VARCHAR(50),
    delivered_date VARCHAR(50),
    promised_days INT,
    actual_days DECIMAL(10,2)
);

CREATE TABLE raw_inventory (
    product_id INT,
    snapshot_month VARCHAR(50),
    opening_stock INT,
    units_sold INT,
    closing_stock INT
);

/* ================================================================
   2. LOAD CSVs
   Replace C:/PATH/ with the folder containing the extracted CSV files.
   If Workbench blocks LOCAL INFILE, enable local_infile in the client.
   ================================================================ */

LOAD DATA LOCAL INFILE 'C:/PATH/customers_messy.csv'
INTO TABLE raw_customers
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/PATH/orders_messy.csv'
INTO TABLE raw_orders
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/PATH/order_items_messy.csv'
INTO TABLE raw_order_items
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/PATH/products_messy.csv'
INTO TABLE raw_products
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/PATH/returns_messy.csv'
INTO TABLE raw_returns
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/PATH/delivery_messy.csv'
INTO TABLE raw_delivery
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/PATH/inventory_messy.csv'
INTO TABLE raw_inventory
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

/* ================================================================
   3. CLEANED VIEWS
   ================================================================ */

CREATE OR REPLACE VIEW customers_clean AS
SELECT DISTINCT
    TRIM(customer_id) AS customer_id,
    TRIM(customer_name) AS customer_name,
    CASE LOWER(TRIM(region))
        WHEN 'lagos' THEN 'Lagos'
        WHEN 'abuja' THEN 'Abuja'
        WHEN 'ibadan' THEN 'Ibadan'
        WHEN 'enugu' THEN 'Enugu'
        WHEN 'benin city' THEN 'Benin City'
        WHEN 'kano' THEN 'Kano'
        WHEN 'port harcourt' THEN 'Port Harcourt'
        WHEN 'ilorin' THEN 'Ilorin'
        ELSE TRIM(region)
    END AS region,
    STR_TO_DATE(NULLIF(TRIM(signup_date), ''), '%Y-%m-%d') AS signup_date,
    TRIM(acquisition_channel) AS acquisition_channel,
    TRIM(segment) AS segment,
    NULLIF(TRIM(email), '') AS email
FROM raw_customers;

CREATE OR REPLACE VIEW orders_clean AS
SELECT DISTINCT
    order_id,
    TRIM(customer_id) AS customer_id,
    STR_TO_DATE(NULLIF(TRIM(order_date), ''), '%Y-%m-%d %H:%i:%s') AS order_date,
    TRIM(status) AS status,
    CASE LOWER(TRIM(payment_method))
        WHEN 'card' THEN 'Card'
        ELSE TRIM(payment_method)
    END AS payment_method,
    TRIM(sales_channel) AS sales_channel
FROM raw_orders;

CREATE OR REPLACE VIEW order_items_clean AS
SELECT DISTINCT
    order_id,
    product_id,
    quantity,
    CASE
        WHEN TRIM(unit_price) REGEXP '^-?[0-9]+(\\.[0-9]+)?$'
        THEN CAST(TRIM(unit_price) AS DECIMAL(18,2))
        ELSE NULL
    END AS unit_price,
    discount_rate
FROM raw_order_items;

CREATE OR REPLACE VIEW products_clean AS
SELECT DISTINCT
    product_id,
    TRIM(product_name) AS product_name,
    TRIM(category) AS category,
    list_price,
    TRIM(status) AS status
FROM raw_products;

CREATE OR REPLACE VIEW returns_clean AS
SELECT DISTINCT
    order_id,
    STR_TO_DATE(NULLIF(TRIM(return_date), ''), '%Y-%m-%d') AS return_date,
    TRIM(reason) AS reason,
    TRIM(return_status) AS return_status,
    refund_rate
FROM raw_returns;

CREATE OR REPLACE VIEW delivery_clean AS
SELECT DISTINCT
    order_id,
    STR_TO_DATE(NULLIF(TRIM(dispatch_date), ''), '%Y-%m-%d') AS dispatch_date,
    STR_TO_DATE(NULLIF(TRIM(promised_date), ''), '%Y-%m-%d') AS promised_date,
    STR_TO_DATE(NULLIF(TRIM(delivered_date), ''), '%Y-%m-%d') AS delivered_date,
    promised_days,
    actual_days
FROM raw_delivery;

CREATE OR REPLACE VIEW inventory_clean AS
SELECT DISTINCT
    product_id,
    STR_TO_DATE(NULLIF(TRIM(snapshot_month), ''), '%Y-%m-%d') AS snapshot_month,
    opening_stock,
    units_sold,
    closing_stock
FROM raw_inventory;

/* ================================================================
   4. DATA QUALITY CHECKS
   ================================================================ */

-- Invalid order dates
SELECT COUNT(*) AS invalid_order_dates
FROM orders_clean
WHERE order_date IS NULL;

-- Invalid / unusable unit prices
SELECT COUNT(*) AS invalid_unit_prices
FROM order_items_clean
WHERE unit_price IS NULL;

-- Missing quantities
SELECT COUNT(*) AS missing_quantities
FROM order_items_clean
WHERE quantity IS NULL;

-- Delivery records without a delivered date
SELECT COUNT(*) AS undelivered_or_missing_delivery_dates
FROM delivery_clean
WHERE delivered_date IS NULL OR actual_days IS NULL;

-- Orders with no matching customer
SELECT COUNT(*) AS orders_without_customer
FROM orders_clean o
LEFT JOIN customers_clean c ON c.customer_id = o.customer_id
WHERE c.customer_id IS NULL;

-- Returned-status orders with no return-table record (known data limitation)
SELECT COUNT(*) AS returned_orders_without_return_record
FROM orders_clean o
LEFT JOIN returns_clean r ON r.order_id = o.order_id
WHERE o.status = 'Returned'
  AND r.order_id IS NULL;

/* ================================================================
   5. CORE KPI CALCULATIONS — Q1 vs Q2 2026
   ================================================================ */

DROP TEMPORARY TABLE IF EXISTS tmp_completed_orders;
CREATE TEMPORARY TABLE tmp_completed_orders AS
SELECT
    o.order_id,
    o.customer_id,
    o.order_date
FROM orders_clean o
WHERE o.status = 'Completed'
  AND o.order_date IS NOT NULL
  AND o.order_date >= '2026-01-01'
  AND o.order_date <  '2026-07-01';

-- Revenue
SELECT
    YEAR(o.order_date) AS year,
    QUARTER(o.order_date) AS quarter,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount_rate)), 2) AS revenue
FROM tmp_completed_orders o
JOIN order_items_clean oi ON oi.order_id = o.order_id
GROUP BY YEAR(o.order_date), QUARTER(o.order_date)
ORDER BY year, quarter;

-- Orders
SELECT
    YEAR(order_date) AS year,
    QUARTER(order_date) AS quarter,
    COUNT(DISTINCT order_id) AS orders
FROM tmp_completed_orders
GROUP BY YEAR(order_date), QUARTER(order_date)
ORDER BY year, quarter;

-- Customers
SELECT
    YEAR(order_date) AS year,
    QUARTER(order_date) AS quarter,
    COUNT(DISTINCT customer_id) AS customers
FROM tmp_completed_orders
GROUP BY YEAR(order_date), QUARTER(order_date)
ORDER BY year, quarter;

-- Purchase frequency = completed orders / unique completed customers
SELECT
    YEAR(order_date) AS year,
    QUARTER(order_date) AS quarter,
    COUNT(DISTINCT order_id) / COUNT(DISTINCT customer_id) AS purchase_frequency
FROM tmp_completed_orders
GROUP BY YEAR(order_date), QUARTER(order_date)
ORDER BY year, quarter;

-- Repeat customer rate = customers with >1 completed order / customers
WITH customer_orders AS (
    SELECT customer_id, COUNT(DISTINCT order_id) AS order_count
    FROM tmp_completed_orders
    GROUP BY customer_id
)
SELECT
    COUNT(*) AS customers,
    SUM(order_count > 1) AS repeat_customers,
    ROUND(100 * SUM(order_count > 1) / COUNT(*), 2) AS repeat_customer_rate
FROM customer_orders;

-- Payment failure rate: all valid Q1/Q2 orders, NOT only completed orders
SELECT
    YEAR(order_date) AS year,
    QUARTER(order_date) AS quarter,
    COUNT(*) AS all_orders,
    SUM(status = 'Failed') AS failed_orders,
    ROUND(100 * SUM(status = 'Failed') / COUNT(*), 2) AS payment_failure_rate
FROM orders_clean
WHERE order_date IS NOT NULL
  AND order_date >= '2026-01-01'
  AND order_date <  '2026-07-01'
GROUP BY YEAR(order_date), QUARTER(order_date)
ORDER BY year, quarter;

-- Returned orders
SELECT
    YEAR(order_date) AS year,
    QUARTER(order_date) AS quarter,
    COUNT(DISTINCT order_id) AS returned_orders
FROM orders_clean
WHERE status = 'Returned'
  AND order_date IS NOT NULL
  AND order_date >= '2026-01-01'
  AND order_date <  '2026-07-01'
GROUP BY YEAR(order_date), QUARTER(order_date)
ORDER BY year, quarter;

/* ================================================================
   6. SEASONALITY CHECK — Q1 2025 vs Q2 2025 vs Q1 2026 vs Q2 2026
   ================================================================ */

SELECT
    YEAR(o.order_date) AS year,
    QUARTER(o.order_date) AS quarter,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount_rate)), 2) AS revenue,
    COUNT(DISTINCT o.order_id) AS orders,
    COUNT(DISTINCT o.customer_id) AS customers
FROM orders_clean o
JOIN order_items_clean oi ON oi.order_id = o.order_id
WHERE o.status = 'Completed'
  AND o.order_date IS NOT NULL
  AND o.order_date >= '2025-01-01'
  AND o.order_date <  '2026-07-01'
GROUP BY YEAR(o.order_date), QUARTER(o.order_date)
ORDER BY year, quarter;

/* ================================================================
   7. CHURN BASE — FIXED 771 Q1 CUSTOMERS
   ================================================================ */

DROP TEMPORARY TABLE IF EXISTS tmp_q1_customers;
DROP TEMPORARY TABLE IF EXISTS tmp_q2_customers;
DROP TEMPORARY TABLE IF EXISTS tmp_churn_base;

CREATE TEMPORARY TABLE tmp_q1_customers AS
SELECT DISTINCT customer_id
FROM orders_clean
WHERE status = 'Completed'
  AND order_date >= '2026-01-01'
  AND order_date <  '2026-04-01';

CREATE TEMPORARY TABLE tmp_q2_customers AS
SELECT DISTINCT customer_id
FROM orders_clean
WHERE status = 'Completed'
  AND order_date >= '2026-04-01'
  AND order_date <  '2026-07-01';

CREATE TEMPORARY TABLE tmp_churn_base AS
SELECT
    q1.customer_id,
    CASE WHEN q2.customer_id IS NULL THEN 1 ELSE 0 END AS churned
FROM tmp_q1_customers q1
LEFT JOIN tmp_q2_customers q2
    ON q2.customer_id = q1.customer_id;

SELECT
    COUNT(*) AS q1_customers,
    SUM(churned) AS churned_customers,
    ROUND(100 * SUM(churned) / COUNT(*), 2) AS churn_rate
FROM tmp_churn_base;

/* ================================================================
   8. DELIVERY HYPOTHESIS
   Definition:
   - Delayed = at least one Q1 completed order with actual_days > promised_days
   - No delay = no delayed order and at least one known delivery duration
   - Unknown = no usable delivery duration
   ================================================================ */

DROP TEMPORARY TABLE IF EXISTS tmp_delivery_exposure;

CREATE TEMPORARY TABLE tmp_delivery_exposure AS
SELECT
    b.customer_id,
    CASE
        WHEN MAX(CASE WHEN d.actual_days > d.promised_days THEN 1 ELSE 0 END) = 1
            THEN 'Delayed'
        WHEN MAX(CASE WHEN d.actual_days IS NOT NULL THEN 1 ELSE 0 END) = 1
            THEN 'No Delay'
        ELSE 'Unknown'
    END AS delivery_exposure
FROM tmp_churn_base b
LEFT JOIN orders_clean o
    ON o.customer_id = b.customer_id
   AND o.status = 'Completed'
   AND o.order_date >= '2026-01-01'
   AND o.order_date <  '2026-04-01'
LEFT JOIN delivery_clean d
    ON d.order_id = o.order_id
GROUP BY b.customer_id;

SELECT
    e.delivery_exposure,
    COUNT(*) AS customers,
    SUM(b.churned) AS churned,
    ROUND(100 * SUM(b.churned) / COUNT(*), 2) AS churn_rate
FROM tmp_delivery_exposure e
JOIN tmp_churn_base b ON b.customer_id = e.customer_id
GROUP BY e.delivery_exposure;

-- Region-level delivery performance
SELECT
    c.region,
    ROUND(AVG(d.actual_days), 2) AS avg_actual_days,
    ROUND(AVG(d.promised_days), 2) AS avg_promised_days,
    ROUND(AVG(d.actual_days - d.promised_days), 2) AS avg_delay_days,
    ROUND(100 * AVG(d.actual_days > d.promised_days), 2) AS delayed_delivery_rate
FROM orders_clean o
JOIN customers_clean c ON c.customer_id = o.customer_id
JOIN delivery_clean d ON d.order_id = o.order_id
WHERE o.status = 'Completed'
  AND o.order_date >= '2026-01-01'
  AND o.order_date <  '2026-07-01'
  AND d.actual_days IS NOT NULL
GROUP BY c.region
ORDER BY avg_delay_days DESC;

/* ================================================================
   9. RETURN HYPOTHESIS
   Return exposure = Q1 completed order has at least one matching return
   record. Return date is NOT used to restrict the return because the original
   investigation treated the return as linked to the Q1 order.
   ================================================================ */

DROP TEMPORARY TABLE IF EXISTS tmp_return_exposure;

CREATE TEMPORARY TABLE tmp_return_exposure AS
SELECT
    b.customer_id,
    CASE WHEN EXISTS (
        SELECT 1
        FROM orders_clean o
        JOIN returns_clean r ON r.order_id = o.order_id
        WHERE o.customer_id = b.customer_id
          AND o.status = 'Completed'
          AND o.order_date >= '2026-01-01'
          AND o.order_date <  '2026-04-01'
    ) THEN 1 ELSE 0 END AS return_exposure
FROM tmp_churn_base b;

SELECT
    CASE WHEN e.return_exposure = 1 THEN 'Return' ELSE 'No Return' END AS group_name,
    COUNT(*) AS customers,
    SUM(b.churned) AS churned,
    ROUND(100 * SUM(b.churned) / COUNT(*), 2) AS churn_rate
FROM tmp_return_exposure e
JOIN tmp_churn_base b ON b.customer_id = e.customer_id
GROUP BY e.return_exposure;

-- Return reasons among Q1-linked returns
SELECT
    r.reason,
    r.return_status,
    COUNT(*) AS return_records,
    COUNT(DISTINCT o.customer_id) AS customers
FROM returns_clean r
JOIN orders_clean o ON o.order_id = r.order_id
WHERE o.status = 'Completed'
  AND o.order_date >= '2026-01-01'
  AND o.order_date <  '2026-04-01'
GROUP BY r.reason, r.return_status
ORDER BY customers DESC;

/* ================================================================
   10. CANCELLATION HYPOTHESIS
   ================================================================ */

DROP TEMPORARY TABLE IF EXISTS tmp_cancellation_exposure;
CREATE TEMPORARY TABLE tmp_cancellation_exposure AS
SELECT
    b.customer_id,
    CASE WHEN EXISTS (
        SELECT 1 FROM orders_clean o
        WHERE o.customer_id = b.customer_id
          AND o.status = 'Cancelled'
          AND o.order_date >= '2026-01-01'
          AND o.order_date <  '2026-04-01'
    ) THEN 1 ELSE 0 END AS cancellation_exposure
FROM tmp_churn_base b;

SELECT
    CASE WHEN e.cancellation_exposure = 1 THEN 'Cancellation' ELSE 'No Cancellation' END AS group_name,
    COUNT(*) AS customers,
    SUM(b.churned) AS churned,
    ROUND(100 * SUM(b.churned) / COUNT(*), 2) AS churn_rate
FROM tmp_cancellation_exposure e
JOIN tmp_churn_base b ON b.customer_id = e.customer_id
GROUP BY e.cancellation_exposure;

/* ================================================================
   11. PAYMENT FAILURE HYPOTHESIS
   ================================================================ */

DROP TEMPORARY TABLE IF EXISTS tmp_payment_failure_exposure;
CREATE TEMPORARY TABLE tmp_payment_failure_exposure AS
SELECT
    b.customer_id,
    CASE WHEN EXISTS (
        SELECT 1 FROM orders_clean o
        WHERE o.customer_id = b.customer_id
          AND o.status = 'Failed'
          AND o.order_date >= '2026-01-01'
          AND o.order_date <  '2026-04-01'
    ) THEN 1 ELSE 0 END AS payment_failure_exposure
FROM tmp_churn_base b;

SELECT
    CASE WHEN e.payment_failure_exposure = 1 THEN 'Experienced Failure' ELSE 'Never Experienced Failure' END AS group_name,
    COUNT(*) AS customers,
    SUM(b.churned) AS churned,
    ROUND(100 * SUM(b.churned) / COUNT(*), 2) AS churn_rate
FROM tmp_payment_failure_exposure e
JOIN tmp_churn_base b ON b.customer_id = e.customer_id
GROUP BY e.payment_failure_exposure;

/* ================================================================
   12. PRODUCT AVAILABILITY HYPOTHESIS
   Proxy used in the investigation:
   available_months = number of monthly snapshots where closing_stock > 0.
   Exposure = Q1 customer purchased a product whose available_months declined
   from Q1 to Q2.

   NOTE: This is a proxy for availability, not a true stockout rate.
   ================================================================ */

DROP TEMPORARY TABLE IF EXISTS tmp_product_availability;
CREATE TEMPORARY TABLE tmp_product_availability AS
SELECT
    product_id,
    SUM(CASE WHEN snapshot_month >= '2026-01-01' AND snapshot_month < '2026-04-01' AND closing_stock > 0 THEN 1 ELSE 0 END) AS q1_available_months,
    SUM(CASE WHEN snapshot_month >= '2026-04-01' AND snapshot_month < '2026-07-01' AND closing_stock > 0 THEN 1 ELSE 0 END) AS q2_available_months
FROM inventory_clean
GROUP BY product_id;

SELECT
    p.product_id,
    p.product_name,
    p.category,
    a.q1_available_months,
    a.q2_available_months,
    a.q2_available_months - a.q1_available_months AS change_in_available_months
FROM tmp_product_availability a
JOIN products_clean p ON p.product_id = a.product_id
WHERE a.q2_available_months < a.q1_available_months
ORDER BY change_in_available_months, p.product_name;

DROP TEMPORARY TABLE IF EXISTS tmp_availability_exposure;
CREATE TEMPORARY TABLE tmp_availability_exposure AS
SELECT DISTINCT
    b.customer_id,
    CASE WHEN EXISTS (
        SELECT 1
        FROM orders_clean o
        JOIN order_items_clean oi ON oi.order_id = o.order_id
        JOIN tmp_product_availability a ON a.product_id = oi.product_id
        WHERE o.customer_id = b.customer_id
          AND o.status = 'Completed'
          AND o.order_date >= '2026-01-01'
          AND o.order_date <  '2026-04-01'
          AND a.q2_available_months < a.q1_available_months
    ) THEN 1 ELSE 0 END AS availability_decline_exposure
FROM tmp_churn_base b;

SELECT
    CASE WHEN e.availability_decline_exposure = 1 THEN 'Availability Decline' ELSE 'No Availability Decline' END AS group_name,
    COUNT(*) AS customers,
    SUM(b.churned) AS churned,
    ROUND(100 * SUM(b.churned) / COUNT(*), 2) AS churn_rate
FROM tmp_availability_exposure e
JOIN tmp_churn_base b ON b.customer_id = e.customer_id
GROUP BY e.availability_decline_exposure;

/* ================================================================
   13. PRICE HYPOTHESIS
   Use actual selling price (unit_price), not static list_price.
   The threshold should be set explicitly. The original investigation used
   a "significant increase" definition; adjust @price_threshold_pct if your
   final saved analysis used a different threshold.
   ================================================================ */

SET @price_threshold_pct = 10.00;

DROP TEMPORARY TABLE IF EXISTS tmp_product_prices;
CREATE TEMPORARY TABLE tmp_product_prices AS
SELECT
    oi.product_id,
    AVG(CASE WHEN o.order_date >= '2026-01-01' AND o.order_date < '2026-04-01' THEN oi.unit_price END) AS q1_avg_price,
    AVG(CASE WHEN o.order_date >= '2026-04-01' AND o.order_date < '2026-07-01' THEN oi.unit_price END) AS q2_avg_price
FROM orders_clean o
JOIN order_items_clean oi ON oi.order_id = o.order_id
WHERE o.status = 'Completed'
  AND o.order_date >= '2026-01-01'
  AND o.order_date <  '2026-07-01'
  AND oi.unit_price IS NOT NULL
GROUP BY oi.product_id;

SELECT
    p.product_id,
    p.product_name,
    pp.q1_avg_price,
    pp.q2_avg_price,
    ROUND(100 * (pp.q2_avg_price - pp.q1_avg_price) / NULLIF(pp.q1_avg_price,0), 2) AS price_change_pct
FROM tmp_product_prices pp
JOIN products_clean p ON p.product_id = pp.product_id
WHERE pp.q1_avg_price IS NOT NULL
  AND pp.q2_avg_price IS NOT NULL
ORDER BY price_change_pct DESC;

DROP TEMPORARY TABLE IF EXISTS tmp_price_exposure;
CREATE TEMPORARY TABLE tmp_price_exposure AS
SELECT
    b.customer_id,
    CASE WHEN EXISTS (
        SELECT 1
        FROM orders_clean o
        JOIN order_items_clean oi ON oi.order_id = o.order_id
        JOIN tmp_product_prices pp ON pp.product_id = oi.product_id
        WHERE o.customer_id = b.customer_id
          AND o.status = 'Completed'
          AND o.order_date >= '2026-01-01'
          AND o.order_date <  '2026-04-01'
          AND pp.q1_avg_price IS NOT NULL
          AND pp.q2_avg_price IS NOT NULL
          AND 100 * (pp.q2_avg_price - pp.q1_avg_price) / NULLIF(pp.q1_avg_price,0) >= @price_threshold_pct
    ) THEN 1 ELSE 0 END AS price_increase_exposure
FROM tmp_churn_base b;

SELECT
    CASE WHEN e.price_increase_exposure = 1 THEN 'Price Increase Exposure' ELSE 'No Price Increase Exposure' END AS group_name,
    COUNT(*) AS customers,
    SUM(b.churned) AS churned,
    ROUND(100 * SUM(b.churned) / COUNT(*), 2) AS churn_rate
FROM tmp_price_exposure e
JOIN tmp_churn_base b ON b.customer_id = e.customer_id
GROUP BY e.price_increase_exposure;

/* ================================================================
   14. CHURN EXPOSURE FLAGS + OVERLAP ANALYSIS
   ================================================================ */

DROP TEMPORARY TABLE IF EXISTS tmp_issue_flags;
CREATE TEMPORARY TABLE tmp_issue_flags AS
SELECT
    b.customer_id,
    b.churned,
    COALESCE(d.delivery_exposure = 'Delayed', 0) AS delivery,
    COALESCE(r.return_exposure = 1, 0) AS return_issue,
    COALESCE(c.cancellation_exposure = 1, 0) AS cancellation,
    COALESCE(a.availability_decline_exposure = 1, 0) AS availability,
    COALESCE(f.payment_failure_exposure = 1, 0) AS payment_failure,
    COALESCE(p.price_increase_exposure = 1, 0) AS price_increase
FROM tmp_churn_base b
LEFT JOIN tmp_delivery_exposure d ON d.customer_id = b.customer_id
LEFT JOIN tmp_return_exposure r ON r.customer_id = b.customer_id
LEFT JOIN tmp_cancellation_exposure c ON c.customer_id = b.customer_id
LEFT JOIN tmp_availability_exposure a ON a.customer_id = b.customer_id
LEFT JOIN tmp_payment_failure_exposure f ON f.customer_id = b.customer_id
LEFT JOIN tmp_price_exposure p ON p.customer_id = b.customer_id;

-- Exposure among churners. These percentages overlap and are NOT causal shares.
SELECT
    SUM(CASE WHEN churned=1 AND delivery=1 THEN 1 ELSE 0 END) AS delivery_churners,
    SUM(CASE WHEN churned=1 AND return_issue=1 THEN 1 ELSE 0 END) AS return_churners,
    SUM(CASE WHEN churned=1 AND cancellation=1 THEN 1 ELSE 0 END) AS cancellation_churners,
    SUM(CASE WHEN churned=1 AND availability=1 THEN 1 ELSE 0 END) AS availability_churners
FROM tmp_issue_flags;

-- Number of identified issues experienced by each churned customer
SELECT
    issue_count,
    COUNT(*) AS churned_customers,
    ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_churners
FROM (
    SELECT
        customer_id,
        (delivery + return_issue + cancellation + availability) AS issue_count
    FROM tmp_issue_flags
    WHERE churned = 1
) x
GROUP BY issue_count
ORDER BY issue_count;

-- Exact two-issue combinations
SELECT
    CASE
        WHEN delivery=1 AND availability=1 AND cancellation=0 AND return_issue=0 THEN 'Delivery + Availability'
        WHEN delivery=1 AND cancellation=1 AND availability=0 AND return_issue=0 THEN 'Delivery + Cancellation'
        WHEN cancellation=1 AND availability=1 AND delivery=0 AND return_issue=0 THEN 'Cancellation + Availability'
        WHEN return_issue=1 AND cancellation=1 AND delivery=0 AND availability=0 THEN 'Return + Cancellation'
        WHEN return_issue=1 AND availability=1 AND delivery=0 AND cancellation=0 THEN 'Return + Availability'
        ELSE 'Other'
    END AS combination,
    COUNT(*) AS customers
FROM tmp_issue_flags
WHERE churned=1
  AND (delivery + return_issue + cancellation + availability) = 2
GROUP BY combination
ORDER BY customers DESC;

/* Specific alternative-explanation check:
   Among churners with delivery delays, how many also experienced an
   availability decline? This tests whether delivery and availability may be
   connected rather than independent root causes.
*/
SELECT
    COUNT(*) AS churned_with_delivery_and_availability
FROM tmp_issue_flags
WHERE churned=1
  AND delivery=1
  AND availability=1;

SELECT
    COUNT(*) AS delivery_delay_churners,
    SUM(availability=1) AS also_availability_decline,
    ROUND(100 * SUM(availability=1) / NULLIF(COUNT(*),0), 2) AS pct_of_delivery_churners_also_exposed_to_availability
FROM tmp_issue_flags
WHERE churned=1
  AND delivery=1;

/* ================================================================
   15. CHURN PROFILE — REGION, SEGMENT, ACQUISITION CHANNEL
   ================================================================ */

SELECT
    c.region,
    COUNT(*) AS q1_customers,
    SUM(b.churned) AS churned,
    ROUND(100 * SUM(b.churned) / COUNT(*), 2) AS churn_rate
FROM tmp_churn_base b
JOIN customers_clean c ON c.customer_id = b.customer_id
GROUP BY c.region
ORDER BY churn_rate DESC;

SELECT
    c.segment,
    COUNT(*) AS q1_customers,
    SUM(b.churned) AS churned,
    ROUND(100 * SUM(b.churned) / COUNT(*), 2) AS churn_rate
FROM tmp_churn_base b
JOIN customers_clean c ON c.customer_id = b.customer_id
GROUP BY c.segment
ORDER BY churn_rate DESC;

SELECT
    c.acquisition_channel,
    COUNT(*) AS q1_customers,
    SUM(b.churned) AS churned,
    ROUND(100 * SUM(b.churned) / COUNT(*), 2) AS churn_rate
FROM tmp_churn_base b
JOIN customers_clean c ON c.customer_id = b.customer_id
GROUP BY c.acquisition_channel
ORDER BY churn_rate DESC;

/* ================================================================
   16. OPERATIONAL / PRODUCT DRILL-DOWNS
   ================================================================ */

-- Product-level availability change
SELECT
    p.product_name,
    p.category,
    a.q1_available_months,
    a.q2_available_months,
    a.q2_available_months - a.q1_available_months AS availability_change
FROM tmp_product_availability a
JOIN products_clean p ON p.product_id=a.product_id
ORDER BY availability_change, p.product_name;

-- Product-level Q1/Q2 selling price change
SELECT
    p.product_name,
    p.category,
    ROUND(pp.q1_avg_price,2) AS q1_avg_price,
    ROUND(pp.q2_avg_price,2) AS q2_avg_price,
    ROUND(100 * (pp.q2_avg_price-pp.q1_avg_price)/NULLIF(pp.q1_avg_price,0),2) AS price_change_pct
FROM tmp_product_prices pp
JOIN products_clean p ON p.product_id=pp.product_id
WHERE pp.q1_avg_price IS NOT NULL AND pp.q2_avg_price IS NOT NULL
ORDER BY price_change_pct DESC;

/* ================================================================
   17. FINAL REPORT CHECKPOINTS
   Known checkpoints from the completed investigation.
   Run the preceding queries and compare these values.
   ================================================================

   Q1 2026 -> Q2 2026:
   Revenue:             413,059,933.09 -> 404,722,832.57  (-2.02%)
   Orders:              1,189 -> 1,178                       (-0.93%)
   Customers:           771 -> 746                          (-3.24%)
   Returned orders:     61 -> 61                            (0.00%)
   Payment failure:     6.95% -> 6.94%                      (-0.01 pp)
   Repeat customer:     39.82% -> 40.21%                    (+0.39 pp)
   Churned customers:   302 / 771                           (39.17%)

   Hypothesis findings from the completed investigation:
   Delivery:            supported association
   Returns:             supported association
   Availability:        supported, modest association
   Cancellations:       supported association
   Price:               not supported
   Payment failures:    not supported
   Seasonality:         not supported

   IMPORTANT:
   The final historical exposure counts were based on the exact definitions
   used during the original analysis. If a rebuilt query produces a different
   exposure count, do not silently alter the data to force a match. Reconcile
   the definition/cleaning logic first.
*/

/* ================================================================
   18. RECOMMENDED FINAL VALIDATION QUERIES
   ================================================================ */

-- Confirm Q1 base population
SELECT COUNT(*) AS q1_customer_base FROM tmp_q1_customers;

-- Confirm Q2 customer population
SELECT COUNT(*) AS q2_customer_base FROM tmp_q2_customers;

-- Confirm churn
SELECT
    COUNT(*) AS q1_customers,
    SUM(churned) AS churned,
    COUNT(*) - SUM(churned) AS retained,
    ROUND(100 * SUM(churned) / COUNT(*),2) AS churn_rate
FROM tmp_churn_base;

-- Confirm all issue flags are customer-level and mutually allowed to overlap
SELECT
    COUNT(*) AS total_customers,
    SUM(churned) AS churners,
    SUM(delivery) AS delivery_exposed,
    SUM(return_issue) AS return_exposed,
    SUM(cancellation) AS cancellation_exposed,
    SUM(availability) AS availability_exposed
FROM tmp_issue_flags;

/* END */
/*
 T&M COMPANY — E-COMMERCE PERFORMANCE DETERIORATION INSPECTION
 ENHANCED ANALYSIS / RECOVERY SCRIPT
 Analysis period: Q1 2026 vs Q2 2026

 Run the reconstructed master script first:
   tm_ecommerce_rebuild.sql

 This file adds analyses that strengthen the final business story without
 replacing the original investigation:
   1) Revenue-driver decomposition
   2) AOV, revenue/customer and units/order
   3) Historical Q1 revenue associated with customers who later churned
   4) Channel / category / payment-method diagnostics
   5) Delivery SLA and return-rate diagnostics
   6) Inventory pressure / availability diagnostics
   7) Customer issue overlap and alternative-explanation checks
   8) Churn-profile stability checks for small groups
   9) Final evidence-vs-assumption checklist

 IMPORTANT:
 - Association is not causation.
 - Historical Q1 revenue from churned customers is NOT automatically lost Q2
   revenue; it is a counterfactual-free exposure measure.
 - Inventory availability uses monthly closing stock as a proxy, not a true
   point-in-time stockout measure.
*/

USE tm_ecommerce_analysis;

/* ================================================================
   A. CORE PERFORMANCE DRIVER METRICS
   ================================================================ */

DROP TEMPORARY TABLE IF EXISTS tmp_enhanced_order_revenue;
CREATE TEMPORARY TABLE tmp_enhanced_order_revenue AS
SELECT
    o.order_id,
    o.customer_id,
    o.order_date,
    QUARTER(o.order_date) AS quarter_no,
    SUM(oi.quantity * oi.unit_price * (1 - oi.discount_rate)) AS order_revenue,
    SUM(oi.quantity) AS units,
    SUM(oi.quantity * oi.unit_price) AS gross_item_value,
    SUM(oi.quantity * oi.unit_price * oi.discount_rate) AS discount_value
FROM orders_clean o
JOIN order_items_clean oi ON oi.order_id = o.order_id
WHERE o.status = 'Completed'
  AND o.order_date >= '2026-01-01'
  AND o.order_date <  '2026-07-01'
  AND oi.unit_price IS NOT NULL
GROUP BY o.order_id, o.customer_id, o.order_date, QUARTER(o.order_date);

SELECT
    CONCAT('Q', quarter_no) AS quarter,
    ROUND(SUM(order_revenue),2) AS revenue,
    COUNT(*) AS orders,
    COUNT(DISTINCT customer_id) AS customers,
    ROUND(SUM(order_revenue)/COUNT(*),2) AS average_order_value,
    ROUND(SUM(order_revenue)/COUNT(DISTINCT customer_id),2) AS revenue_per_customer,
    ROUND(COUNT(*)/COUNT(DISTINCT customer_id),4) AS purchase_frequency,
    ROUND(SUM(units)/COUNT(*),2) AS units_per_order,
    ROUND(100*SUM(discount_value)/NULLIF(SUM(gross_item_value),0),2) AS effective_discount_rate
FROM tmp_enhanced_order_revenue
GROUP BY quarter_no
ORDER BY quarter_no;

/* Revenue decomposition:
   Revenue = Customers x Purchase Frequency x AOV.
   This does NOT prove causality; it identifies the mechanical contributors
   to the observed Q1 -> Q2 revenue movement.
*/
WITH q AS (
    SELECT
        quarter_no,
        SUM(order_revenue) revenue,
        COUNT(*) orders,
        COUNT(DISTINCT customer_id) customers
    FROM tmp_enhanced_order_revenue
    GROUP BY quarter_no
), x AS (
    SELECT
        MAX(CASE WHEN quarter_no=1 THEN revenue END) q1_revenue,
        MAX(CASE WHEN quarter_no=2 THEN revenue END) q2_revenue,
        MAX(CASE WHEN quarter_no=1 THEN orders END) q1_orders,
        MAX(CASE WHEN quarter_no=2 THEN orders END) q2_orders,
        MAX(CASE WHEN quarter_no=1 THEN customers END) q1_customers,
        MAX(CASE WHEN quarter_no=2 THEN customers END) q2_customers
    FROM q
)
SELECT
    ROUND(q2_revenue-q1_revenue,2) AS revenue_change,
    ROUND(100*(q2_revenue-q1_revenue)/q1_revenue,2) AS revenue_change_pct,
    ROUND(100*(q2_customers-q1_customers)/q1_customers,2) AS customer_change_pct,
    ROUND(100*((q2_revenue/q2_customers)-(q1_revenue/q1_customers))/(q1_revenue/q1_customers),2) AS revenue_per_customer_change_pct,
    ROUND(100*(q2_orders/q2_customers-q1_orders/q1_customers)/(q1_orders/q1_customers),2) AS purchase_frequency_change_pct,
    ROUND(100*((q2_revenue/q2_orders)-(q1_revenue/q1_orders))/(q1_revenue/q1_orders),2) AS aov_change_pct
FROM x;

/* ================================================================
   B. HISTORICAL VALUE ASSOCIATED WITH CHURNED CUSTOMERS
   ================================================================
   This answers: how much Q1 revenue came from customers who subsequently
   did not complete a Q2 order?
   It is NOT a claim that this exact amount was lost in Q2.
   ================================================================ */

WITH q1_customers AS (
    SELECT DISTINCT customer_id
    FROM orders_clean
    WHERE status='Completed'
      AND order_date >= '2026-01-01' AND order_date < '2026-04-01'
),
q2_customers AS (
    SELECT DISTINCT customer_id
    FROM orders_clean
    WHERE status='Completed'
      AND order_date >= '2026-04-01' AND order_date < '2026-07-01'
),
q1_customer_revenue AS (
    SELECT
        o.customer_id,
        SUM(oi.quantity * oi.unit_price * (1-oi.discount_rate)) AS q1_revenue
    FROM orders_clean o
    JOIN order_items_clean oi ON oi.order_id=o.order_id
    WHERE o.status='Completed'
      AND o.order_date >= '2026-01-01' AND o.order_date < '2026-04-01'
      AND oi.unit_price IS NOT NULL
    GROUP BY o.customer_id
), churn_value AS (
    SELECT r.q1_revenue
    FROM q1_customer_revenue r
    JOIN q1_customers q1 ON q1.customer_id=r.customer_id
    LEFT JOIN q2_customers q2 ON q2.customer_id=r.customer_id
    WHERE q2.customer_id IS NULL
)
SELECT
    COUNT(*) AS churned_customers,
    ROUND(SUM(q1_revenue),2) AS q1_revenue_from_churned_customers,
    ROUND(100*SUM(q1_revenue)/(SELECT SUM(q1_revenue) FROM q1_customer_revenue),2) AS pct_of_q1_revenue_from_churned_customers,
    ROUND(AVG(q1_revenue),2) AS avg_q1_revenue_per_churned_customer
FROM churn_value;

/* ================================================================
   C. CHANNEL / CATEGORY / PAYMENT DIAGNOSTICS
   ================================================================ */

-- Sales channel: revenue, orders, customers, AOV by quarter.
SELECT
    QUARTER(o.order_date) AS quarter_no,
    o.sales_channel,
    ROUND(SUM(oi.quantity*oi.unit_price*(1-oi.discount_rate)),2) AS revenue,
    COUNT(DISTINCT o.order_id) AS orders,
    COUNT(DISTINCT o.customer_id) AS customers,
    ROUND(SUM(oi.quantity*oi.unit_price*(1-oi.discount_rate))/COUNT(DISTINCT o.order_id),2) AS aov
FROM orders_clean o
JOIN order_items_clean oi ON oi.order_id=o.order_id
WHERE o.status='Completed'
  AND o.order_date >= '2026-01-01' AND o.order_date < '2026-07-01'
  AND oi.unit_price IS NOT NULL
GROUP BY QUARTER(o.order_date), o.sales_channel
ORDER BY quarter_no, revenue DESC;

-- Product category: revenue and volume by quarter.
SELECT
    QUARTER(o.order_date) AS quarter_no,
    p.category,
    ROUND(SUM(oi.quantity*oi.unit_price*(1-oi.discount_rate)),2) AS revenue,
    SUM(oi.quantity) AS units,
    COUNT(DISTINCT o.order_id) AS orders,
    COUNT(DISTINCT o.customer_id) AS customers
FROM orders_clean o
JOIN order_items_clean oi ON oi.order_id=o.order_id
JOIN products_clean p ON p.product_id=oi.product_id
WHERE o.status='Completed'
  AND o.order_date >= '2026-01-01' AND o.order_date < '2026-07-01'
  AND oi.unit_price IS NOT NULL
GROUP BY QUARTER(o.order_date), p.category
ORDER BY quarter_no, revenue DESC;

-- Payment method: failed-order rate by quarter.
SELECT
    YEAR(order_date) AS year,
    QUARTER(order_date) AS quarter_no,
    payment_method,
    COUNT(*) AS attempts,
    SUM(status='Failed') AS failed_attempts,
    ROUND(100*SUM(status='Failed')/COUNT(*),2) AS failure_rate
FROM orders_clean
WHERE order_date >= '2026-01-01' AND order_date < '2026-07-01'
GROUP BY YEAR(order_date), QUARTER(order_date), payment_method
ORDER BY quarter_no, failure_rate DESC;

/* ================================================================
   D. DELIVERY DIAGNOSTICS
   ================================================================ */

SELECT
    QUARTER(o.order_date) AS quarter_no,
    COUNT(DISTINCT o.order_id) AS completed_orders_with_delivery,
    ROUND(AVG(d.actual_days),2) AS avg_actual_days,
    ROUND(AVG(d.promised_days),2) AS avg_promised_days,
    ROUND(AVG(d.actual_days-d.promised_days),2) AS avg_delay_days,
    ROUND(100*AVG(CASE WHEN d.actual_days<=d.promised_days THEN 1 ELSE 0 END),2) AS on_time_rate,
    ROUND(100*AVG(CASE WHEN d.actual_days>d.promised_days THEN 1 ELSE 0 END),2) AS delayed_rate,
    SUM(CASE WHEN d.actual_days IS NULL OR d.promised_days IS NULL THEN 1 ELSE 0 END) AS unknown_delivery_records
FROM orders_clean o
LEFT JOIN delivery_clean d ON d.order_id=o.order_id
WHERE o.status='Completed'
  AND o.order_date >= '2026-01-01' AND o.order_date < '2026-07-01'
GROUP BY QUARTER(o.order_date)
ORDER BY quarter_no;

-- Delivery delay by region.
SELECT
    QUARTER(o.order_date) AS quarter_no,
    c.region,
    COUNT(DISTINCT o.order_id) AS orders,
    ROUND(AVG(d.actual_days),2) AS avg_actual_days,
    ROUND(AVG(d.promised_days),2) AS avg_promised_days,
    ROUND(AVG(d.actual_days-d.promised_days),2) AS avg_delay_days,
    ROUND(100*AVG(d.actual_days>d.promised_days),2) AS delayed_rate
FROM orders_clean o
JOIN customers_clean c ON c.customer_id=o.customer_id
LEFT JOIN delivery_clean d ON d.order_id=o.order_id
WHERE o.status='Completed'
  AND o.order_date >= '2026-01-01' AND o.order_date < '2026-07-01'
  AND d.actual_days IS NOT NULL AND d.promised_days IS NOT NULL
GROUP BY QUARTER(o.order_date), c.region
ORDER BY quarter_no, avg_delay_days DESC;

/* ================================================================
   E. RETURNS / CANCELLATIONS DIAGNOSTICS
   ================================================================ */

SELECT
    QUARTER(o.order_date) AS quarter_no,
    COUNT(DISTINCT o.order_id) AS completed_orders,
    COUNT(DISTINCT CASE WHEN r.order_id IS NOT NULL THEN o.order_id END) AS returned_orders,
    ROUND(100*COUNT(DISTINCT CASE WHEN r.order_id IS NOT NULL THEN o.order_id END)/COUNT(DISTINCT o.order_id),2) AS return_rate
FROM orders_clean o
LEFT JOIN returns_clean r ON r.order_id=o.order_id
WHERE o.status='Completed'
  AND o.order_date >= '2026-01-01' AND o.order_date < '2026-07-01'
GROUP BY QUARTER(o.order_date)
ORDER BY quarter_no;

SELECT
    QUARTER(o.order_date) AS quarter_no,
    r.reason,
    r.return_status,
    COUNT(*) AS return_records,
    COUNT(DISTINCT o.customer_id) AS customers
FROM returns_clean r
JOIN orders_clean o ON o.order_id=r.order_id
WHERE o.order_date >= '2026-01-01' AND o.order_date < '2026-07-01'
GROUP BY QUARTER(o.order_date), r.reason, r.return_status
ORDER BY quarter_no, customers DESC;

SELECT
    QUARTER(order_date) AS quarter_no,
    COUNT(*) AS total_orders,
    SUM(status='Cancelled') AS cancelled_orders,
    ROUND(100*SUM(status='Cancelled')/COUNT(*),2) AS cancellation_rate
FROM orders_clean
WHERE order_date >= '2026-01-01' AND order_date < '2026-07-01'
GROUP BY QUARTER(order_date)
ORDER BY quarter_no;

/* ================================================================
   F. INVENTORY PRESSURE / AVAILABILITY
   ================================================================ */

SELECT
    QUARTER(snapshot_month) AS quarter_no,
    COUNT(DISTINCT product_id) AS products_tracked,
    SUM(closing_stock=0) AS product_months_at_zero_stock,
    ROUND(100*SUM(closing_stock=0)/COUNT(*),2) AS zero_closing_stock_rate,
    SUM(units_sold) AS units_sold_from_inventory_table,
    SUM(opening_stock) AS opening_stock_units,
    SUM(closing_stock) AS closing_stock_units
FROM inventory_clean
WHERE snapshot_month >= '2026-01-01' AND snapshot_month < '2026-07-01'
GROUP BY QUARTER(snapshot_month)
ORDER BY quarter_no;

/* ================================================================
   G. CHURN ISSUE OVERLAP — FOUR MAIN SUPPORTED ASSOCIATIONS
   ================================================================ */

-- Uses the existing customer-level exposure tables from the master script.
-- This deliberately excludes payment/price from the primary issue count.
SELECT
    SUM(CASE WHEN b.churned=1 THEN 1 ELSE 0 END) AS churners,
    SUM(CASE WHEN b.churned=1 AND d.delivery_exposure='Delayed' THEN 1 ELSE 0 END) AS delivery_exposed,
    SUM(CASE WHEN b.churned=1 AND r.return_exposure=1 THEN 1 ELSE 0 END) AS return_exposed,
    SUM(CASE WHEN b.churned=1 AND c.cancellation_exposure=1 THEN 1 ELSE 0 END) AS cancellation_exposed,
    SUM(CASE WHEN b.churned=1 AND a.availability_decline_exposure=1 THEN 1 ELSE 0 END) AS availability_exposed
FROM tmp_churn_base b
LEFT JOIN tmp_delivery_exposure d ON d.customer_id=b.customer_id
LEFT JOIN tmp_return_exposure r ON r.customer_id=b.customer_id
LEFT JOIN tmp_cancellation_exposure c ON c.customer_id=b.customer_id
LEFT JOIN tmp_availability_exposure a ON a.customer_id=b.customer_id;

-- Delivery vs availability overlap among delivery-exposed churners.
SELECT
    COUNT(*) AS delivery_exposed_churners,
    SUM(a.availability_decline_exposure=1) AS also_exposed_to_availability_decline,
    ROUND(100*SUM(a.availability_decline_exposure=1)/COUNT(*),2) AS pct_also_exposed_to_availability
FROM tmp_churn_base b
JOIN tmp_delivery_exposure d ON d.customer_id=b.customer_id
JOIN tmp_availability_exposure a ON a.customer_id=b.customer_id
WHERE b.churned=1
  AND d.delivery_exposure='Delayed';

/* ================================================================
   H. CHURN PROFILE — ADD SAMPLE-SIZE GUARDRAILS
   ================================================================
   A high churn rate from a tiny group should not be presented as a strong
   business conclusion. The output flags groups below 30 Q1 customers.
   ================================================================ */

SELECT
    c.region,
    COUNT(*) AS q1_customers,
    SUM(b.churned) AS churned,
    ROUND(100*SUM(b.churned)/COUNT(*),2) AS churn_rate,
    CASE WHEN COUNT(*) < 30 THEN 'Small sample — interpret cautiously' ELSE 'Adequate group size' END AS sample_note
FROM tmp_churn_base b
JOIN customers_clean c ON c.customer_id=b.customer_id
GROUP BY c.region
ORDER BY churn_rate DESC;

SELECT
    c.segment,
    COUNT(*) AS q1_customers,
    SUM(b.churned) AS churned,
    ROUND(100*SUM(b.churned)/COUNT(*),2) AS churn_rate,
    CASE WHEN COUNT(*) < 30 THEN 'Small sample — interpret cautiously' ELSE 'Adequate group size' END AS sample_note
FROM tmp_churn_base b
JOIN customers_clean c ON c.customer_id=b.customer_id
GROUP BY c.segment
ORDER BY churn_rate DESC;

SELECT
    c.acquisition_channel,
    COUNT(*) AS q1_customers,
    SUM(b.churned) AS churned,
    ROUND(100*SUM(b.churned)/COUNT(*),2) AS churn_rate,
    CASE WHEN COUNT(*) < 30 THEN 'Small sample — interpret cautiously' ELSE 'Adequate group size' END AS sample_note
FROM tmp_churn_base b
JOIN customers_clean c ON c.customer_id=b.customer_id
GROUP BY c.acquisition_channel
ORDER BY churn_rate DESC;

/* ================================================================
   I. EVIDENCE VS ASSUMPTION CHECKLIST
   ================================================================ */

SELECT 'Revenue declined Q1 -> Q2' AS finding, 'Observed KPI change' AS evidence_type
UNION ALL SELECT 'Customer count declined Q1 -> Q2', 'Observed KPI change'
UNION ALL SELECT '302 of 771 Q1 customers did not return in Q2', 'Observed customer-level outcome'
UNION ALL SELECT 'Delivery exposure associated with higher churn', 'Association — not causation'
UNION ALL SELECT 'Return exposure associated with higher churn', 'Association — not causation'
UNION ALL SELECT 'Availability decline associated with modestly higher churn', 'Association — proxy measure'
UNION ALL SELECT 'Cancellation exposure associated with higher churn', 'Association — cause unknown'
UNION ALL SELECT 'Price exposure did not support the churn hypothesis', 'Observed test result'
UNION ALL SELECT 'Payment-failure exposure did not support the churn hypothesis', 'Observed test result'
UNION ALL SELECT 'One prior year does not fully rule out seasonality', 'Limitation'
UNION ALL SELECT 'Returned-status orders can lack return-table records', 'Data-quality limitation'
UNION ALL SELECT 'Availability is based on monthly closing stock', 'Measurement limitation';

/* END ENHANCED ANALYSIS */
