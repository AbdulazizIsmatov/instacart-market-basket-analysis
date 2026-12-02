-- =====================================================================
-- STEP 6 - Check values for the Power BI dashboard (25% sample)
-- =====================================================================
-- The same measures as powerbi/measures.dax, calculated in SQL on the
-- sample views from step 4. If a card or chart in Power BI shows a
-- different number, something is wrong in the model (usually a
-- relationship, a data type, or a filter left on a visual).
-- The results are written out in powerbi/check_values.md.
--
-- pgAdmin tip: select one query and press F5 to run only that one.
-- =====================================================================

SET work_mem = '256MB';

-- One wide view: every item with its order, customer and product columns.
-- This is what the Power BI model "sees" once the relationships are in place.
CREATE OR REPLACE VIEW powerbi.dashboard_base AS
SELECT i.order_id, i.user_id, i.product_id, i.reordered,
       o.order_number, o.order_dow, o.day_name, o.order_hour_of_day,
       o.hour_bucket, o.hour_bucket_sort, o.days_since_prior_order,
       c.customer_segment, c.segment_sort,
       p.product_name, p.aisle, p.department
FROM powerbi.order_items i
JOIN powerbi.orders o    ON o.order_id = i.order_id
JOIN powerbi.customers c ON c.user_id = o.user_id
JOIN powerbi.products p  ON p.product_id = i.product_id;


-- 1. KPI cards with no slicer selected
WITH items AS (
    SELECT COUNT(DISTINCT order_id)   AS total_orders,
           COUNT(DISTINCT user_id)    AS total_customers,
           COUNT(*)                   AS total_items,
           COUNT(DISTINCT product_id) AS products_ordered,
           SUM(reordered)             AS reordered_items,
           COUNT(DISTINCT CASE WHEN customer_segment = 'Loyal' THEN order_id END) AS loyal_orders,
           COUNT(DISTINCT CASE WHEN order_dow IN (0, 6) THEN order_id END)        AS weekend_orders,
           COUNT(DISTINCT CASE WHEN days_since_prior_order IS NOT NULL THEN order_id END) AS repeat_orders
    FROM powerbi.dashboard_base
),
first30 AS (
    SELECT ROUND(100.0 * SUM(reordered) / COUNT(*), 2) AS reorder_rate_first_30
    FROM powerbi.dashboard_base
    WHERE order_number <= 30
),
days AS (       -- averaged over ORDERS, not items
    SELECT ROUND(AVG(days_since_prior_order), 2) AS avg_days_between_orders
    FROM powerbi.orders
)
SELECT total_orders,
       total_customers,
       total_items,
       products_ordered,
       ROUND(1.0 * total_items / total_orders, 2)      AS avg_basket_size,
       reordered_items,
       total_items - reordered_items                   AS first_time_items,
       ROUND(100.0 * reordered_items / total_items, 2) AS reorder_rate_pct,
       d.avg_days_between_orders,
       ROUND(1.0 * total_orders / total_customers, 2)  AS avg_orders_per_customer,
       ROUND(100.0 * loyal_orders / total_orders, 2)   AS loyal_share_of_orders_pct,
       ROUND(100.0 * weekend_orders / total_orders, 2) AS weekend_share_of_orders_pct,
       repeat_orders,
       f.reorder_rate_first_30
FROM items
CROSS JOIN first30 f
CROSS JOIN days d;
-- Expected: 838,724 orders, 51,552 customers, 8,535,406 items, 47,284 products,
--           basket 10.18, reorder rate 59.07%, 10.97 days


-- 2. Slicer test: Department = Produce
WITH produce AS (
    SELECT * FROM powerbi.dashboard_base WHERE department = 'Produce'
)
SELECT COUNT(DISTINCT order_id)                                   AS total_orders,
       COUNT(DISTINCT user_id)                                    AS total_customers,
       COUNT(*)                                                   AS total_items,
       ROUND(1.0 * COUNT(*) / COUNT(DISTINCT order_id), 2)        AS avg_basket_size,
       ROUND(100.0 * SUM(reordered) / COUNT(*), 2)                AS reorder_rate_pct,
       (SELECT ROUND(AVG(days_since_prior_order), 2)              -- one value per order
        FROM (SELECT DISTINCT order_id, days_since_prior_order FROM produce) x) AS avg_days_between_orders
FROM produce;


-- 3. Orders and basket size by day of week
SELECT day_name,
       COUNT(DISTINCT order_id)                            AS total_orders,
       ROUND(1.0 * COUNT(*) / COUNT(DISTINCT order_id), 2) AS avg_basket_size
FROM powerbi.dashboard_base
GROUP BY order_dow, day_name
ORDER BY order_dow;


-- 4. Orders and basket size by time of day
SELECT hour_bucket,
       COUNT(DISTINCT order_id)                            AS total_orders,
       ROUND(1.0 * COUNT(*) / COUNT(DISTINCT order_id), 2) AS avg_basket_size
FROM powerbi.dashboard_base
GROUP BY hour_bucket_sort, hour_bucket
ORDER BY hour_bucket_sort;


-- 5. Customer segments
WITH segment_items AS (
    SELECT customer_segment, segment_sort,
           COUNT(DISTINCT user_id)                      AS total_customers,
           COUNT(DISTINCT order_id)                     AS total_orders,
           ROUND(100.0 * SUM(reordered) / COUNT(*), 2)  AS reorder_rate_pct
    FROM powerbi.dashboard_base
    GROUP BY customer_segment, segment_sort
),
segment_days AS (    -- averaged over orders, not items
    SELECT c.customer_segment, ROUND(AVG(o.days_since_prior_order), 2) AS avg_days_between_orders
    FROM powerbi.orders o
    JOIN powerbi.customers c ON c.user_id = o.user_id
    GROUP BY c.customer_segment
)
SELECT s.customer_segment, s.total_customers, s.total_orders, s.reorder_rate_pct, d.avg_days_between_orders
FROM segment_items s
JOIN segment_days d ON d.customer_segment = s.customer_segment
ORDER BY s.segment_sort;


-- 6. Top 10 departments by items
SELECT department,
       COUNT(*)                                    AS total_items,
       ROUND(100.0 * SUM(reordered) / COUNT(*), 2) AS reorder_rate_pct
FROM powerbi.dashboard_base
GROUP BY department
ORDER BY total_items DESC
LIMIT 10;


-- 7. Top 10 products by orders
SELECT product_name,
       department,
       COUNT(DISTINCT order_id)                    AS total_orders,
       ROUND(100.0 * SUM(reordered) / COUNT(*), 2) AS reorder_rate_pct
FROM powerbi.dashboard_base
GROUP BY product_name, department
ORDER BY total_orders DESC
LIMIT 10;


-- 8. Top 10 aisles by items
SELECT aisle, COUNT(*) AS total_items
FROM powerbi.dashboard_base
GROUP BY aisle
ORDER BY total_items DESC
LIMIT 10;


-- 9. Matrix: orders by day and time of day
--    FILTER (WHERE ...) counts only the rows of one time bucket per column.
SELECT day_name,
       COUNT(DISTINCT order_id) FILTER (WHERE hour_bucket = 'Morning')   AS morning,
       COUNT(DISTINCT order_id) FILTER (WHERE hour_bucket = 'Afternoon') AS afternoon,
       COUNT(DISTINCT order_id) FILTER (WHERE hour_bucket = 'Evening')   AS evening,
       COUNT(DISTINCT order_id) FILTER (WHERE hour_bucket = 'Night')     AS night
FROM powerbi.dashboard_base
GROUP BY order_dow, day_name
ORDER BY order_dow;
