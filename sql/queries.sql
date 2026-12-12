-- Olist delivery-time project - analytical queries.
-- Run against output/data/olist.db (built by data_cleaned.py, see schema.sql).
-- Every query answers one question from the exploratory analysis.

-- 1. Headline numbers for the delivered orders: volume, average delivery time, late share, money.
SELECT COUNT(*)                            AS delivered_orders,
       ROUND(AVG(delivery_days), 2)        AS avg_delivery_days,
       ROUND(AVG(freight), 2)              AS avg_freight_brl,
       ROUND(AVG(payment_value), 2)        AS avg_order_value_brl,
       ROUND(100.0 * SUM(is_late) / COUNT(*), 1) AS late_share_pct
FROM orders_master
WHERE order_status = 'delivered' AND delivery_days IS NOT NULL;

-- 2. Delivery time by customer state: which states wait longest (states with 200+ orders).
SELECT c.customer_state,
       COUNT(*)                          AS delivered_orders,
       ROUND(AVG(o.delivery_days), 1)    AS avg_delivery_days,
       ROUND(100.0 * SUM(o.is_late) / COUNT(*), 1) AS late_share_pct
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered' AND o.delivery_days IS NOT NULL
GROUP BY c.customer_state
HAVING COUNT(*) >= 200
ORDER BY avg_delivery_days DESC;

-- 3. Monthly order volume and the delivery time of each month.
SELECT purchase_month,
       COUNT(*)                          AS orders,
       ROUND(AVG(delivery_days), 2)      AS avg_delivery_days,
       ROUND(100.0 * SUM(is_late) / COUNT(delivery_days), 1) AS late_share_pct
FROM orders
WHERE order_status = 'delivered' AND delivery_days IS NOT NULL
GROUP BY purchase_month
ORDER BY purchase_month;

-- 4. Freight versus delivery time: do expensive-freight orders take longer?
SELECT CASE WHEN freight < 10 THEN 'a. under R$10'
            WHEN freight < 20 THEN 'b. R$10-20'
            WHEN freight < 30 THEN 'c. R$20-30'
            WHEN freight < 50 THEN 'd. R$30-50'
            ELSE                   'e. R$50 and over' END AS freight_band,
       COUNT(*)                          AS orders,
       ROUND(AVG(freight), 2)            AS avg_freight_brl,
       ROUND(AVG(delivery_days), 2)      AS avg_delivery_days,
       ROUND(100.0 * SUM(is_late) / COUNT(*), 1) AS late_share_pct
FROM orders_master
WHERE order_status = 'delivered' AND delivery_days IS NOT NULL AND freight IS NOT NULL
GROUP BY freight_band
ORDER BY freight_band;

-- 5. Payment mix: how customers pay, and how long each group waits.
SELECT main_payment,
       COUNT(*)                          AS orders,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM orders_master
                                 WHERE order_status = 'delivered' AND main_payment IS NOT NULL), 1) AS share_pct,
       ROUND(AVG(payment_value), 2)      AS avg_order_value_brl,
       ROUND(AVG(max_installments), 2)   AS avg_installments,
       ROUND(AVG(delivery_days), 2)      AS avg_delivery_days
FROM orders_master
WHERE order_status = 'delivered' AND delivery_days IS NOT NULL AND main_payment IS NOT NULL
GROUP BY main_payment
ORDER BY orders DESC;

-- 6. Worst states by late share (200+ delivered orders).
SELECT c.customer_state,
       COUNT(*)                          AS delivered_orders,
       ROUND(100.0 * SUM(o.is_late) / COUNT(*), 1) AS late_share_pct,
       ROUND(AVG(o.delay_days), 1)       AS avg_delay_days
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered' AND o.delivery_days IS NOT NULL
GROUP BY c.customer_state
HAVING COUNT(*) >= 200
ORDER BY late_share_pct DESC
LIMIT 10;

-- 7. Category means: average delivery time per product category (200+ orders), slowest first.
SELECT oi.category,
       COUNT(DISTINCT oi.order_id)       AS orders,
       ROUND(AVG(o.delivery_days), 2)    AS avg_delivery_days,
       ROUND(AVG(oi.freight_value), 2)   AS avg_item_freight_brl
FROM order_items oi
JOIN orders o ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered' AND o.delivery_days IS NOT NULL
GROUP BY oi.category
HAVING COUNT(DISTINCT oi.order_id) >= 200
ORDER BY avg_delivery_days DESC
LIMIT 15;

-- 8. Estimate accuracy: how the delivery date promised at checkout compares with reality.
SELECT CASE WHEN delay_days < 0 THEN 'a. early'
            WHEN delay_days = 0 THEN 'b. on the estimated day'
            ELSE                     'c. late' END AS outcome,
       COUNT(*)                          AS orders,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM orders
                                 WHERE order_status = 'delivered' AND delivery_days IS NOT NULL), 1) AS share_pct,
       ROUND(AVG(ABS(delay_days)), 1)    AS avg_abs_days_off_estimate
FROM orders
WHERE order_status = 'delivered' AND delivery_days IS NOT NULL
GROUP BY outcome
ORDER BY outcome;

-- 9. Review score versus delivery time: how much does a slow delivery cost in satisfaction?
SELECT r.review_score,
       COUNT(*)                          AS orders,
       ROUND(AVG(o.delivery_days), 2)    AS avg_delivery_days,
       ROUND(100.0 * SUM(o.is_late) / COUNT(*), 1) AS late_share_pct
FROM orders o
JOIN reviews r ON r.order_id = o.order_id
WHERE o.order_status = 'delivered' AND o.delivery_days IS NOT NULL
GROUP BY r.review_score
ORDER BY r.review_score DESC;

-- 10. Same-state versus cross-state delivery: does distance to the seller show up in the target?
SELECT CASE WHEN c.customer_state = s.seller_state THEN 'a. same state'
            ELSE 'b. different state' END AS route,
       COUNT(DISTINCT o.order_id)        AS orders,
       ROUND(AVG(o.delivery_days), 2)    AS avg_delivery_days,
       ROUND(100.0 * SUM(o.is_late) / COUNT(*), 1) AS late_share_pct
FROM orders o
JOIN customers c   ON c.customer_id = o.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
JOIN sellers s     ON s.seller_id = oi.seller_id
WHERE o.order_status = 'delivered' AND o.delivery_days IS NOT NULL
GROUP BY route
ORDER BY route;

-- 11. Biggest categories by revenue, with their delivery time.
SELECT oi.category,
       COUNT(DISTINCT oi.order_id)       AS orders,
       ROUND(SUM(oi.gross), 0)           AS revenue_brl,
       ROUND(AVG(o.delivery_days), 2)    AS avg_delivery_days
FROM order_items oi
JOIN orders o ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered' AND o.delivery_days IS NOT NULL
GROUP BY oi.category
ORDER BY revenue_brl DESC
LIMIT 10;
