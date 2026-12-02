-- =====================================================================
-- STEP 3 - Clean the data and add helper columns
-- =====================================================================
-- Reads the raw.* tables from step 1 and builds the clean tables:
--   departments, aisles, products, order_products, orders, customers
-- Every decision below comes from what 02_inspect.sql showed.
-- All decisions and before/after counts are in data_cleaning_log.md.
--
-- Run the whole file at once (pgAdmin: F5). It takes about 3-5 minutes.
-- If any quality check at the end fails, it stops with an error message.
-- =====================================================================

SET work_mem = '256MB';      -- more memory for big GROUP BYs in this session only (faster)

DROP TABLE IF EXISTS customers, order_products, orders, products, aisles, departments CASCADE;


-- ---------------------------------------------------------------------
-- 1. departments and aisles
--    - 'missing' is renamed to 'Unknown' so it reads as a category, not an error
--    - 'other' is kept (it is a real catch-all category) and shown as 'Other'
--    - first letter capitalised, only for nicer chart labels
-- ---------------------------------------------------------------------
CREATE TABLE departments AS
SELECT department_id::SMALLINT AS department_id,
       CASE WHEN department = 'missing' THEN 'Unknown'
            ELSE UPPER(LEFT(department, 1)) || SUBSTR(department, 2) END AS department
FROM raw.departments;

CREATE TABLE aisles AS
SELECT aisle_id::SMALLINT AS aisle_id,
       CASE WHEN aisle = 'missing' THEN 'Unknown'
            ELSE UPPER(LEFT(aisle, 1)) || SUBSTR(aisle, 2) END AS aisle
FROM raw.aisles;

ALTER TABLE departments ADD PRIMARY KEY (department_id);
ALTER TABLE aisles      ADD PRIMARY KEY (aisle_id);


-- ---------------------------------------------------------------------
-- 2. products
--    - remove the stray backslash in front of inch signs:  6\" Cake -> 6" Cake
--    - trim spaces at the edges, including 4 invisible non-breaking spaces
--      (CHR(160)) at the end of some names. Plain TRIM() only removes normal spaces.
--    - collapse double spaces to one, BUT only when the result is still a
--      unique name. For 37 products the double space is the only difference
--      from another product ("Organic  Whole Milk" vs "Organic Whole Milk").
--      Collapsing those would make two products look like one in every chart,
--      so those names keep their double space.
--    - is_unclassified = 1 for products in the Unknown / Other department
--    - names that differ only by upper/lower case are NOT merged:
--      they have different product_ids, so they are different products
-- ---------------------------------------------------------------------
CREATE TABLE products AS
WITH step1 AS (          -- backslash removed, edges trimmed
    SELECT product_id::INTEGER                  AS product_id,
           TRIM(BOTH ' ' || CHR(160) FROM REPLACE(product_name, '\', '')) AS name_trimmed,
           aisle_id::SMALLINT                   AS aisle_id,
           department_id::SMALLINT              AS department_id
    FROM raw.products
),
step2 AS (               -- name with single spaces + how many products would share that name
    SELECT *,
           REGEXP_REPLACE(name_trimmed, ' +', ' ', 'g') AS name_single_spaced,
           COUNT(*) OVER (PARTITION BY REGEXP_REPLACE(name_trimmed, ' +', ' ', 'g')) AS products_with_this_name
    FROM step1
)
SELECT s.product_id,
       CASE WHEN s.products_with_this_name = 1 THEN s.name_single_spaced
            ELSE s.name_trimmed END AS product_name,
       s.aisle_id,
       s.department_id,
       CASE WHEN d.department IN ('Unknown', 'Other') THEN 1 ELSE 0 END::SMALLINT AS is_unclassified
FROM step2 s
JOIN departments d ON d.department_id = s.department_id;

ALTER TABLE products ADD PRIMARY KEY (product_id);
ALTER TABLE products ADD FOREIGN KEY (aisle_id)      REFERENCES aisles (aisle_id);
ALTER TABLE products ADD FOREIGN KEY (department_id) REFERENCES departments (department_id);


-- ---------------------------------------------------------------------
-- 3. order_products = prior + train stacked, with a `source` column
--    Step 2 showed the two files share no order_id, so UNION ALL adds no duplicates.
-- ---------------------------------------------------------------------
CREATE TABLE order_products AS
SELECT order_id::INTEGER           AS order_id,
       product_id::INTEGER         AS product_id,
       add_to_cart_order::SMALLINT AS add_to_cart_order,
       reordered::SMALLINT         AS reordered,
       'prior'::TEXT               AS source
FROM raw.order_products__prior
UNION ALL
SELECT order_id::INTEGER, product_id::INTEGER, add_to_cart_order::SMALLINT, reordered::SMALLINT, 'train'
FROM raw.order_products__train;


-- ---------------------------------------------------------------------
-- 4. orders
--    - DROP the 75,000 eval_set = 'test' orders: they have no line items at all,
--      so they would inflate Total Orders and pull Avg Basket Size down
--    - order_hour_of_day: text '08' -> whole number 8
--    - days_since_prior_order: '15.0' -> whole number 15; NULLs are KEPT.
--      They are first orders (no previous order exists). Filling them with 0
--      would wrongly lower the average days between orders.
--    - helper columns: day_name, hour_bucket, is_first_order, basket_size
--    NOTE: the dataset does not say which weekday 0 is. We use the common
--    reading 0 = Sunday ... 6 = Saturday (the two busiest days are 0 and 1).
-- ---------------------------------------------------------------------
CREATE TABLE orders AS
WITH basket AS (                       -- number of items in every order
    SELECT order_id, COUNT(*) AS basket_size
    FROM order_products
    GROUP BY order_id
),
typed AS (                             -- the raw columns with the right types
    SELECT order_id::INTEGER                           AS order_id,
           user_id::INTEGER                            AS user_id,
           eval_set,
           order_number::SMALLINT                      AS order_number,
           order_dow::SMALLINT                         AS order_dow,
           order_hour_of_day::SMALLINT                 AS order_hour_of_day,
           days_since_prior_order::NUMERIC::SMALLINT   AS days_since_prior_order
    FROM raw.orders
    WHERE eval_set <> 'test'
)
SELECT t.order_id,
       t.user_id,
       t.eval_set,
       t.order_number,
       t.order_dow,
       CASE t.order_dow
            WHEN 0 THEN 'Sunday'    WHEN 1 THEN 'Monday'   WHEN 2 THEN 'Tuesday'
            WHEN 3 THEN 'Wednesday' WHEN 4 THEN 'Thursday' WHEN 5 THEN 'Friday'
            WHEN 6 THEN 'Saturday' END                  AS day_name,
       t.order_hour_of_day,
       CASE WHEN t.order_hour_of_day BETWEEN 6  AND 11 THEN 'Morning'
            WHEN t.order_hour_of_day BETWEEN 12 AND 16 THEN 'Afternoon'
            WHEN t.order_hour_of_day BETWEEN 17 AND 21 THEN 'Evening'
            ELSE 'Night' END                            AS hour_bucket,
       (CASE WHEN t.order_hour_of_day BETWEEN 6  AND 11 THEN 1
             WHEN t.order_hour_of_day BETWEEN 12 AND 16 THEN 2
             WHEN t.order_hour_of_day BETWEEN 17 AND 21 THEN 3
             ELSE 4 END)::SMALLINT                      AS hour_bucket_sort,
       t.days_since_prior_order,
       (CASE WHEN t.order_number = 1 THEN 1 ELSE 0 END)::SMALLINT AS is_first_order,
       b.basket_size::SMALLINT                         AS basket_size
FROM typed t
JOIN basket b ON b.order_id = t.order_id;       -- inner join: an order without items is dropped

ALTER TABLE orders ADD PRIMARY KEY (order_id);
CREATE INDEX ON orders (user_id);

ALTER TABLE order_products ADD PRIMARY KEY (order_id, product_id);
ALTER TABLE order_products ADD FOREIGN KEY (order_id)   REFERENCES orders (order_id);
ALTER TABLE order_products ADD FOREIGN KEY (product_id) REFERENCES products (product_id);


-- ---------------------------------------------------------------------
-- 5. customers = one row per user with the customer segment
--    The limits come from the quartiles of orders per customer
--    (25th percentile = 6, median = 10, 75th percentile = 20):
--      New     = 3-5 orders   (below the 25th percentile)
--      Regular = 6-20 orders  (the middle half)
--      Loyal   = 21+ orders   (above the 75th percentile)
-- ---------------------------------------------------------------------
CREATE TABLE customers AS
SELECT user_id,
       COUNT(*)::SMALLINT AS total_orders,
       CASE WHEN COUNT(*) <= 5  THEN 'New'
            WHEN COUNT(*) <= 20 THEN 'Regular'
            ELSE 'Loyal' END AS customer_segment,
       (CASE WHEN COUNT(*) <= 5  THEN 1
             WHEN COUNT(*) <= 20 THEN 2
             ELSE 3 END)::SMALLINT AS segment_sort
FROM orders
GROUP BY user_id;

ALTER TABLE customers ADD PRIMARY KEY (user_id);
ALTER TABLE orders ADD FOREIGN KEY (user_id) REFERENCES customers (user_id);

ANALYZE;   -- refresh table statistics so the analysis queries run fast


-- ---------------------------------------------------------------------
-- 6. Quality checks on the cleaned data.
--    The primary and foreign keys above already guarantee: no duplicate ids,
--    and no line item without an order or a product.
--    These are the remaining rules. If one fails, the script stops here.
-- ---------------------------------------------------------------------
DO $$
BEGIN
    IF (SELECT COUNT(*) - COUNT(DISTINCT product_name) FROM products) <> 0 THEN
        RAISE EXCEPTION 'Check failed: two products have the same name';
    END IF;
    IF (SELECT SUM(basket_size) FROM orders) <> (SELECT COUNT(*) FROM order_products) THEN
        RAISE EXCEPTION 'Check failed: basket_size does not add up to the number of line items';
    END IF;
    IF (SELECT COUNT(*) FROM orders WHERE (days_since_prior_order IS NULL) <> (is_first_order = 1)) <> 0 THEN
        RAISE EXCEPTION 'Check failed: a NULL gap is not a first order (or the other way round)';
    END IF;
    IF (SELECT COUNT(*) FROM orders WHERE order_dow NOT BETWEEN 0 AND 6 OR order_hour_of_day NOT BETWEEN 0 AND 23) <> 0 THEN
        RAISE EXCEPTION 'Check failed: day or hour out of range';
    END IF;
    IF (SELECT COUNT(*) FROM order_products) <>
       (SELECT COUNT(*) FROM raw.order_products__prior) + (SELECT COUNT(*) FROM raw.order_products__train) THEN
        RAISE EXCEPTION 'Check failed: line items were lost when stacking prior + train';
    END IF;
    RAISE NOTICE 'All quality checks passed.';
END $$;


-- ---------------------------------------------------------------------
-- 7. Numbers for the cleaning log (data_cleaning_log.md)
-- ---------------------------------------------------------------------

-- 7a. Rows before and after cleaning
SELECT 'departments' AS table_name,
       (SELECT COUNT(*) FROM raw.departments) AS raw_rows, (SELECT COUNT(*) FROM departments) AS clean_rows
UNION ALL SELECT 'aisles',   (SELECT COUNT(*) FROM raw.aisles),   (SELECT COUNT(*) FROM aisles)
UNION ALL SELECT 'products', (SELECT COUNT(*) FROM raw.products), (SELECT COUNT(*) FROM products)
UNION ALL SELECT 'orders',   (SELECT COUNT(*) FROM raw.orders),   (SELECT COUNT(*) FROM orders)
UNION ALL SELECT 'order_products (prior + train)',
                 (SELECT COUNT(*) FROM raw.order_products__prior) + (SELECT COUNT(*) FROM raw.order_products__train),
                 (SELECT COUNT(*) FROM order_products)
UNION ALL SELECT 'customers (new table)', NULL, (SELECT COUNT(*) FROM customers);

-- 7b. What each cleaning rule touched
SELECT 'test orders removed' AS what, COUNT(*) AS how_many FROM raw.orders WHERE eval_set = 'test'
UNION ALL SELECT 'first orders with NULL gap (kept)', COUNT(*) FROM orders WHERE days_since_prior_order IS NULL
UNION ALL SELECT 'orders with a gap of exactly 30 days (= 30 or more)', COUNT(*) FROM orders WHERE days_since_prior_order = 30
UNION ALL SELECT 'product names with a stray backslash', COUNT(*) FROM raw.products WHERE POSITION('\' IN product_name) > 0
UNION ALL SELECT 'product names with double or edge spaces', COUNT(*) FROM raw.products
                 WHERE product_name <> TRIM(BOTH ' ' || CHR(160) FROM product_name) OR product_name LIKE '%  %'
UNION ALL SELECT 'names that keep a double space (to stay unique)', COUNT(*) FROM products WHERE product_name LIKE '%  %'
UNION ALL SELECT 'product names changed in total', COUNT(*) FROM products p
                 JOIN raw.products r ON r.product_id::INTEGER = p.product_id
                 WHERE r.product_name <> p.product_name
UNION ALL SELECT 'products in department Unknown', COUNT(*) FROM products p
                 JOIN departments d ON d.department_id = p.department_id WHERE d.department = 'Unknown'
UNION ALL SELECT 'products in department Other', COUNT(*) FROM products p
                 JOIN departments d ON d.department_id = p.department_id WHERE d.department = 'Other';

-- 7c. Customer segments, and the quartiles the limits were taken from
SELECT customer_segment,
       COUNT(*)          AS customers,
       MIN(total_orders) AS min_orders,
       MAX(total_orders) AS max_orders
FROM customers
GROUP BY customer_segment, segment_sort
ORDER BY segment_sort;

SELECT MIN(total_orders)                                          AS min_orders,
       PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY total_orders) AS p25,
       PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY total_orders) AS median,
       PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY total_orders) AS p75,
       MAX(total_orders)                                          AS max_orders
FROM customers;
