-- =====================================================================
-- STEP 5 - SQL analysis: 21 business questions
-- =====================================================================
-- Runs on the FULL cleaned data from step 3 (not the Power BI sample).
--
-- Tables
--   orders          one row per order            (3,346,083 rows)
--   order_products  one row per item in an order (33,819,106 rows)
--   products        one row per product          (49,688 rows)
--   aisles, departments   lookup tables
--   customers       one row per customer with the segment
--
-- Each question is saved as a VIEW in the schema "analysis", so you can
-- look at any answer later with:   SELECT * FROM analysis.q03_top15_products_by_orders;
-- The block at the very end saves every answer as a CSV file in
-- C:/instacart/sql_results/ (create the folder first). Those are the
-- files in the sql_results/ folder of this project.
--
-- Run the whole file at once (pgAdmin: F5). The export at the end takes
-- about 3-5 minutes because every view reads the 33.8 million line items.
-- =====================================================================

SET work_mem = '256MB';

DROP SCHEMA IF EXISTS analysis CASCADE;
CREATE SCHEMA analysis;

-- Q1. Headline numbers for the KPI cards.
-- Two sub-queries because orders and items live at different grains:
-- counting orders from the item table would need a slow DISTINCT.
CREATE VIEW analysis.q01_overview AS
SELECT
    o.total_orders,
    o.total_customers,
    i.total_items,
    i.products_ordered,
    ROUND(1.0 * i.total_items / o.total_orders, 2) AS avg_basket_size,
    ROUND(100.0 * i.reordered_items / i.total_items, 2) AS reorder_rate_pct,
    o.avg_days_between_orders
FROM (
    SELECT COUNT(*)                              AS total_orders,
           COUNT(DISTINCT user_id)               AS total_customers,
           ROUND(AVG(days_since_prior_order), 2) AS avg_days_between_orders  -- AVG skips the nulls of first orders
    FROM orders
) o
CROSS JOIN (
    SELECT COUNT(*)                   AS total_items,
           COUNT(DISTINCT product_id) AS products_ordered,
           SUM(reordered)             AS reordered_items
    FROM order_products
) i;


-- Q2a. Orders by day of week. 0 = Sunday is an assumption (see cleaning log).
CREATE VIEW analysis.q02a_orders_by_day AS
SELECT
    order_dow,
    day_name,
    COUNT(*) AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders   -- window: share of the grand total
FROM orders
GROUP BY order_dow, day_name
ORDER BY order_dow;


-- Q2b. Orders by hour of day (0-23).
CREATE VIEW analysis.q02b_orders_by_hour AS
SELECT
    order_hour_of_day,
    hour_bucket,
    COUNT(*) AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders
FROM orders
GROUP BY order_hour_of_day, hour_bucket
ORDER BY order_hour_of_day;


-- Q3. The 15 products that appear in the most orders.
-- A product appears at most once per order, so COUNT(*) = number of orders.
CREATE VIEW analysis.q03_top15_products_by_orders AS
SELECT
    p.product_name,
    d.department,
    COUNT(*) AS orders,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM orders), 2) AS pct_of_all_orders,
    ROUND(100.0 * AVG(op.reordered), 2) AS reorder_rate_pct
FROM order_products op
JOIN products p    ON p.product_id = op.product_id
JOIN departments d ON d.department_id = p.department_id
GROUP BY p.product_id, p.product_name, d.department   -- product_id is the key, the names are only labels
ORDER BY orders DESC
LIMIT 15;


-- Q4. Products with the highest reorder rate (uses a CTE).
-- Minimum 500 orders, otherwise a product bought 3 times and reordered
-- 3 times would top the list with a meaningless 100%.
CREATE VIEW analysis.q04_top15_products_by_reorder_rate AS
WITH product_stats AS (
    SELECT product_id,
           COUNT(*)       AS orders,
           SUM(reordered) AS reorders
    FROM order_products
    GROUP BY product_id
)
SELECT
    p.product_name,
    d.department,
    s.orders,
    ROUND(100.0 * s.reorders / s.orders, 2) AS reorder_rate_pct
FROM product_stats s
JOIN products p    ON p.product_id = s.product_id
JOIN departments d ON d.department_id = p.department_id
WHERE s.orders >= 500
ORDER BY reorder_rate_pct DESC, s.orders DESC
LIMIT 15;


-- Q5a. Each department's share of all items sold.
CREATE VIEW analysis.q05a_department_share AS
SELECT
    d.department,
    COUNT(*) AS items,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_items
FROM order_products op
JOIN products p    ON p.product_id = op.product_id
JOIN departments d ON d.department_id = p.department_id
GROUP BY d.department
ORDER BY items DESC;


-- Q5b. Each aisle's share of all items, with a running total (window function)
-- to see how few aisles carry most of the volume.
CREATE VIEW analysis.q05b_aisle_share AS
SELECT
    a.aisle,
    d.department,
    COUNT(*) AS items,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_items,
    ROUND(100.0 * SUM(COUNT(*)) OVER (ORDER BY COUNT(*) DESC, a.aisle)
                / SUM(COUNT(*)) OVER (), 2)            AS running_pct_of_items
FROM order_products op
JOIN products p    ON p.product_id = op.product_id
JOIN aisles a      ON a.aisle_id = p.aisle_id
JOIN departments d ON d.department_id = p.department_id
GROUP BY a.aisle, d.department
ORDER BY items DESC, a.aisle;


-- Q6. Reorder rate per department = reordered items / all items.
CREATE VIEW analysis.q06_reorder_rate_by_department AS
SELECT
    d.department,
    COUNT(*)          AS items,
    CAST(SUM(op.reordered) AS BIGINT) AS reordered_items,
    ROUND(100.0 * SUM(op.reordered) / COUNT(*), 2) AS reorder_rate_pct
FROM order_products op
JOIN products p    ON p.product_id = op.product_id
JOIN departments d ON d.department_id = p.department_id
GROUP BY d.department
ORDER BY reorder_rate_pct DESC;


-- Q7. How many days pass between two orders of the same customer.
-- First orders are excluded (no previous order). 30 means "30 or more".
CREATE VIEW analysis.q07_days_between_orders AS
SELECT
    days_since_prior_order,
    COUNT(*) AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders,
    ROUND(100.0 * SUM(COUNT(*)) OVER (ORDER BY days_since_prior_order)
                / SUM(COUNT(*)) OVER (), 2)            AS running_pct       -- running total
FROM orders
WHERE days_since_prior_order IS NOT NULL
GROUP BY days_since_prior_order
ORDER BY days_since_prior_order;


-- Q8. Customer segments (three CTEs): how many customers, orders and items each
-- segment brings. New = 3-5 orders, Regular = 6-20, Loyal = 21+.
CREATE VIEW analysis.q08_customer_segments AS
WITH order_level AS (              -- one row per order, with its segment
    SELECT c.customer_segment, c.segment_sort, o.user_id, o.order_id,
           o.basket_size, o.days_since_prior_order
    FROM orders o
    JOIN customers c ON c.user_id = o.user_id
),
segment_orders AS (
    SELECT customer_segment, segment_sort,
           COUNT(DISTINCT user_id)     AS customers,
           COUNT(*)                    AS orders,
           CAST(SUM(basket_size) AS BIGINT) AS items,
           AVG(basket_size)            AS avg_basket_size,
           AVG(days_since_prior_order) AS avg_days_between_orders
    FROM order_level
    GROUP BY customer_segment, segment_sort
),
segment_reorders AS (              -- reorder rate needs the item table
    SELECT c.customer_segment, AVG(op.reordered) AS reorder_rate
    FROM order_products op
    JOIN orders o    ON o.order_id = op.order_id
    JOIN customers c ON c.user_id = o.user_id
    GROUP BY c.customer_segment
)
SELECT
    s.customer_segment,
    s.customers,
    ROUND(100.0 * s.customers / SUM(s.customers) OVER (), 2) AS pct_of_customers,
    s.orders,
    ROUND(100.0 * s.orders / SUM(s.orders) OVER (), 2)       AS pct_of_orders,
    s.items,
    ROUND(100.0 * s.items / SUM(s.items) OVER (), 2)         AS pct_of_items,
    ROUND(s.avg_basket_size, 2)                              AS avg_basket_size,
    ROUND(s.avg_days_between_orders, 2)                      AS avg_days_between_orders,
    ROUND(100.0 * r.reorder_rate, 2)                         AS reorder_rate_pct
FROM segment_orders s
JOIN segment_reorders r ON r.customer_segment = s.customer_segment
ORDER BY s.segment_sort;


-- Q9. Does loyalty grow? Reorder rate by the customer's 1st, 2nd, 3rd ... order.
-- LAG() (window function) compares each order number with the one before it.
CREATE VIEW analysis.q09_reorder_rate_by_order_number AS
WITH by_order_number AS (
    SELECT o.order_number,
           COUNT(DISTINCT o.order_id)            AS orders,
           ROUND(100.0 * AVG(op.reordered), 2)   AS reorder_rate_pct
    FROM order_products op
    JOIN orders o ON o.order_id = op.order_id
    GROUP BY o.order_number
)
SELECT
    order_number,
    orders,
    reorder_rate_pct,
    ROUND(reorder_rate_pct - LAG(reorder_rate_pct) OVER (ORDER BY order_number), 2) AS change_vs_previous_order
FROM by_order_number
ORDER BY order_number;


-- Q10a. Average basket size by day of week.
CREATE VIEW analysis.q10a_basket_size_by_day AS
SELECT
    order_dow,
    day_name,
    COUNT(*)                   AS orders,
    ROUND(AVG(basket_size), 2) AS avg_basket_size
FROM orders
GROUP BY order_dow, day_name
ORDER BY order_dow;


-- Q10b. Average basket size by hour of day.
CREATE VIEW analysis.q10b_basket_size_by_hour AS
SELECT
    order_hour_of_day,
    COUNT(*)                   AS orders,
    ROUND(AVG(basket_size), 2) AS avg_basket_size
FROM orders
GROUP BY order_hour_of_day
ORDER BY order_hour_of_day;


-- Q11. Products most often added to the cart FIRST.
-- pct_first = of all orders containing the product, how often it was item #1.
CREATE VIEW analysis.q11_first_in_cart AS
SELECT
    p.product_name,
    d.department,
    CAST(SUM(CASE WHEN op.add_to_cart_order = 1 THEN 1 ELSE 0 END) AS BIGINT) AS times_first_in_cart,
    COUNT(*) AS orders,
    ROUND(100.0 * SUM(CASE WHEN op.add_to_cart_order = 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_first
FROM order_products op
JOIN products p    ON p.product_id = op.product_id
JOIN departments d ON d.department_id = p.department_id
GROUP BY p.product_id, p.product_name, d.department
ORDER BY times_first_in_cart DESC
LIMIT 15;


-- Q12. Top 3 products inside every department.
-- CTE + RANK() with PARTITION BY: the ranking restarts for each department.
CREATE VIEW analysis.q12_top3_products_per_department AS
WITH product_orders AS (
    SELECT d.department, p.product_name, COUNT(*) AS orders
    FROM order_products op
    JOIN products p    ON p.product_id = op.product_id
    JOIN departments d ON d.department_id = p.department_id
    GROUP BY d.department, p.product_id, p.product_name
),
ranked AS (
    SELECT department, product_name, orders,
           RANK() OVER (PARTITION BY department ORDER BY orders DESC) AS rank_in_department
    FROM product_orders
)
SELECT department, rank_in_department, product_name, orders
FROM ranked
WHERE rank_in_department <= 3
ORDER BY department, rank_in_department;


-- Q13. Pareto check: how many products make up 50% / 80% / 90% / 100% of items sold?
-- CTE + running total: products are sorted from best seller down and
-- their items are accumulated with SUM() OVER (ORDER BY ...).
CREATE VIEW analysis.q13_product_pareto AS
WITH product_items AS (
    SELECT product_id, COUNT(*) AS items
    FROM order_products
    GROUP BY product_id
),
running AS (
    SELECT product_id, items,
           ROW_NUMBER() OVER (ORDER BY items DESC, product_id) AS product_rank,
           SUM(items)   OVER (ORDER BY items DESC, product_id) AS running_items,
           SUM(items)   OVER ()                                AS total_items,
           COUNT(*)     OVER ()                                AS total_products
    FROM product_items
)
SELECT
    t.target_pct                                  AS pct_of_items_covered,
    MIN(r.product_rank)                           AS products_needed,
    ROUND(100.0 * MIN(r.product_rank) / MAX(r.total_products), 2) AS pct_of_products
FROM (SELECT 50 AS target_pct UNION ALL SELECT 80 UNION ALL SELECT 90 UNION ALL SELECT 100) t
JOIN running r ON 100.0 * r.running_items / r.total_items >= t.target_pct
GROUP BY t.target_pct
ORDER BY t.target_pct;


-- Q14. The 10 busiest day + hour slots of the week (RANK window function).
CREATE VIEW analysis.q14_top10_day_hour_slots AS
WITH slots AS (
    SELECT order_dow, day_name, order_hour_of_day,
           COUNT(*)                   AS orders,
           ROUND(AVG(basket_size), 2) AS avg_basket_size
    FROM orders
    GROUP BY order_dow, day_name, order_hour_of_day
),
ranked AS (
    SELECT *,
           RANK() OVER (ORDER BY orders DESC)                 AS slot_rank,
           ROUND(100.0 * orders / SUM(orders) OVER (), 2)     AS pct_of_orders
    FROM slots
)
SELECT slot_rank, day_name, order_hour_of_day, orders, pct_of_orders, avg_basket_size
FROM ranked
WHERE slot_rank <= 10
ORDER BY slot_rank;


-- Q15. Products with "organic" in the name versus all others.
-- This uses the product name only: there is no organic flag in the data.
CREATE VIEW analysis.q15_organic_vs_conventional AS
SELECT
    CASE WHEN LOWER(p.product_name) LIKE '%organic%' THEN 'Organic' ELSE 'Not organic' END AS product_type,
    COUNT(DISTINCT p.product_id) AS products_ordered,
    COUNT(*)                     AS items,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_items,
    ROUND(100.0 * AVG(op.reordered), 2)                AS reorder_rate_pct
FROM order_products op
JOIN products p ON p.product_id = op.product_id
GROUP BY 1
ORDER BY items DESC;


-- Q16. Do customers who come back sooner behave differently?
-- Orders are grouped by the gap since the previous order.
CREATE VIEW analysis.q16_return_speed_vs_behaviour AS
WITH gaps AS (
    SELECT order_id, basket_size,
           CASE WHEN days_since_prior_order <= 7  THEN '1) 0-7 days'
                WHEN days_since_prior_order <= 14 THEN '2) 8-14 days'
                WHEN days_since_prior_order <= 29 THEN '3) 15-29 days'
                ELSE '4) 30+ days' END AS gap_bucket
    FROM orders
    WHERE days_since_prior_order IS NOT NULL      -- first orders have no gap
)
SELECT
    g.gap_bucket,
    COUNT(DISTINCT g.order_id) AS orders,
    ROUND(100.0 * COUNT(DISTINCT g.order_id) / SUM(COUNT(DISTINCT g.order_id)) OVER (), 2) AS pct_of_orders,
    ROUND(1.0 * COUNT(*) / COUNT(DISTINCT g.order_id), 2) AS avg_basket_size,
    ROUND(100.0 * AVG(op.reordered), 2)                   AS reorder_rate_pct
FROM gaps g
JOIN order_products op ON op.order_id = g.order_id
GROUP BY g.gap_bucket
ORDER BY g.gap_bucket;


-- Q17. Morning / Afternoon / Evening / Night summary.
CREATE VIEW analysis.q17_hour_bucket_summary AS
SELECT
    hour_bucket,
    COUNT(*) AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders,
    ROUND(AVG(basket_size), 2) AS avg_basket_size
FROM orders
GROUP BY hour_bucket, hour_bucket_sort
ORDER BY hour_bucket_sort;


-- Q18. How much volume sits in the Unknown / Other departments?
-- Used to decide whether they can stay in the dashboard totals.
CREATE VIEW analysis.q18_unclassified_share AS
SELECT
    CASE WHEN p.is_unclassified = 1 THEN 'Unknown or Other' ELSE 'Classified' END AS product_group,
    COUNT(DISTINCT p.product_id) AS products_ordered,
    COUNT(*)                     AS items,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_items
FROM order_products op
JOIN products p ON p.product_id = op.product_id
GROUP BY 1
ORDER BY items DESC;
-- =====================================================================
-- Save every answer as a CSV file: C:/instacart/sql_results/<view name>.csv
-- A loop over all views in the "analysis" schema, running COPY for each one.
-- =====================================================================
DO $$
DECLARE
    v RECORD;
BEGIN
    FOR v IN
        SELECT table_name
        FROM information_schema.views
        WHERE table_schema = 'analysis'
        ORDER BY table_name
    LOOP
        EXECUTE format('COPY (SELECT * FROM analysis.%I) TO %L WITH (FORMAT csv, HEADER true, ENCODING ''UTF8'')',
                       v.table_name,
                       'C:/instacart/sql_results/' || v.table_name || '.csv');
        RAISE NOTICE 'Saved %', v.table_name;
    END LOOP;
END $$;
