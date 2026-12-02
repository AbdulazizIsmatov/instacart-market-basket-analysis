-- =====================================================================
-- STEP 4 - Build the 25% customer sample and export it for Power BI
-- =====================================================================
-- 33.8 million line items are too heavy for Power BI on a laptop,
-- so the dashboard uses 25% of the CUSTOMERS (51,552 of 206,209).
-- Each chosen customer keeps ALL orders and ALL items, so baskets,
-- reorder behaviour and segments stay intact. Sampling rows instead
-- would cut baskets in half.
--
-- The 51,552 customer ids were drawn at random once (seed 42) and are
-- saved in data/sample_users.csv, loaded in step 1 as raw.sample_users.
-- Keeping the list fixed means the dashboard shows the same numbers
-- on every machine and every run.
--
-- Output: four CSV files in C:/instacart/clean_data/ (create the folder first)
--   customers.csv, orders.csv, order_items.csv, products.csv
-- These are the files the Power BI report reads.
-- =====================================================================

SET work_mem = '256MB';

DROP SCHEMA IF EXISTS powerbi CASCADE;
CREATE SCHEMA powerbi;

CREATE TABLE powerbi.sample_users AS
SELECT user_id::INTEGER AS user_id
FROM raw.sample_users;

ALTER TABLE powerbi.sample_users ADD PRIMARY KEY (user_id);

-- If you ever want to draw a NEW random 25% sample in SQL instead,
-- replace the CREATE TABLE above with this (the numbers in the dashboard
-- will then change slightly):
--
--   SELECT setseed(0.42);               -- fixed seed = same result every run
--   CREATE TABLE powerbi.sample_users AS
--   SELECT user_id
--   FROM customers
--   ORDER BY random()
--   LIMIT (SELECT ROUND(COUNT(*) * 0.25) FROM customers);


-- ---------------------------------------------------------------------
-- The four Power BI tables (a star schema). Each is a view on the
-- cleaned tables, filtered to the sampled customers.
-- ---------------------------------------------------------------------

-- Dimension: customers
CREATE VIEW powerbi.customers AS
SELECT c.user_id, c.total_orders, c.customer_segment, c.segment_sort
FROM customers c
JOIN powerbi.sample_users s ON s.user_id = c.user_id;

-- Dimension: orders (all helper columns from step 3)
CREATE VIEW powerbi.orders AS
SELECT o.order_id, o.user_id, o.eval_set, o.order_number, o.order_dow, o.day_name,
       o.order_hour_of_day, o.hour_bucket, o.hour_bucket_sort, o.days_since_prior_order,
       o.is_first_order, o.basket_size
FROM orders o
JOIN powerbi.sample_users s ON s.user_id = o.user_id;

-- Fact table: one row per product in an order.
-- user_id is copied in so the customer slicers filter items directly.
CREATE VIEW powerbi.order_items AS
SELECT op.order_id, o.user_id, op.product_id, op.add_to_cart_order, op.reordered, op.source
FROM order_products op
JOIN orders o             ON o.order_id = op.order_id
JOIN powerbi.sample_users s ON s.user_id = o.user_id;

-- Dimension: products, with aisle and department names merged in (one flat table)
CREATE VIEW powerbi.products AS
SELECT p.product_id, p.product_name, a.aisle, d.department, p.is_unclassified
FROM products p
JOIN aisles a      ON a.aisle_id = p.aisle_id
JOIN departments d ON d.department_id = p.department_id;


-- ---------------------------------------------------------------------
-- Export the four tables as CSV files for Power BI
-- ---------------------------------------------------------------------
COPY (SELECT * FROM powerbi.customers   ORDER BY user_id)
  TO 'C:/instacart/clean_data/customers.csv'   WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY (SELECT * FROM powerbi.orders      ORDER BY user_id, order_number)
  TO 'C:/instacart/clean_data/orders.csv'      WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY (SELECT * FROM powerbi.order_items ORDER BY order_id, add_to_cart_order)
  TO 'C:/instacart/clean_data/order_items.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY (SELECT * FROM powerbi.products    ORDER BY product_id)
  TO 'C:/instacart/clean_data/products.csv'    WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');


-- ---------------------------------------------------------------------
-- Does the sample behave like the full data? (ratios should be very close)
-- ---------------------------------------------------------------------
SELECT 'Full data' AS dataset,
       (SELECT COUNT(*) FROM customers)                                AS customers,
       (SELECT COUNT(*) FROM orders)                                   AS orders,
       (SELECT COUNT(*) FROM order_products)                           AS line_items,
       (SELECT ROUND(AVG(basket_size), 2) FROM orders)                 AS avg_basket_size,
       (SELECT ROUND(100.0 * AVG(reordered), 2) FROM order_products)   AS reorder_rate_pct,
       (SELECT ROUND(AVG(days_since_prior_order), 2) FROM orders)      AS avg_days_between_orders
UNION ALL
SELECT '25% sample',
       (SELECT COUNT(*) FROM powerbi.customers),
       (SELECT COUNT(*) FROM powerbi.orders),
       (SELECT COUNT(*) FROM powerbi.order_items),
       (SELECT ROUND(AVG(basket_size), 2) FROM powerbi.orders),
       (SELECT ROUND(100.0 * AVG(reordered), 2) FROM powerbi.order_items),
       (SELECT ROUND(AVG(days_since_prior_order), 2) FROM powerbi.orders);
-- Expected: 51,552 customers, 838,724 orders, 8,535,406 items,
--           basket 10.18 vs 10.11, reorder rate 59.07% vs 59.01%
