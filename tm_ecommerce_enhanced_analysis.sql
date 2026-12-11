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
