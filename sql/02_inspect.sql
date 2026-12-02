-- =====================================================================
-- STEP 2 - Inspect the raw data (READ-ONLY, nothing is changed)
-- =====================================================================
-- Every query here only looks at the raw tables loaded in step 1.
-- What they found decides every cleaning step in 03_clean.sql.
--
-- pgAdmin tip: select one query with the mouse and press F5 to run
-- only that query. Running the whole file shows only the last result.
-- =====================================================================

SET work_mem = '256MB';      -- more memory for big GROUP BYs in this session only (faster)


-- ---------------------------------------------------------------------
-- A. Row counts and empty values (NULL) per column
-- ---------------------------------------------------------------------

-- A1. aisles, departments, products
SELECT 'aisles' AS table_name, COUNT(*) AS total_rows,
       COUNT(*) - COUNT(aisle_id) AS null_id, COUNT(*) - COUNT(aisle) AS null_name,
       NULL::BIGINT AS null_aisle_id, NULL::BIGINT AS null_department_id
FROM raw.aisles
UNION ALL
SELECT 'departments', COUNT(*), COUNT(*) - COUNT(department_id), COUNT(*) - COUNT(department), NULL, NULL
FROM raw.departments
UNION ALL
SELECT 'products', COUNT(*), COUNT(*) - COUNT(product_id), COUNT(*) - COUNT(product_name),
       COUNT(*) - COUNT(aisle_id), COUNT(*) - COUNT(department_id)
FROM raw.products;

-- A2. orders
SELECT COUNT(*)                                 AS total_rows,
       COUNT(*) - COUNT(order_id)               AS null_order_id,
       COUNT(*) - COUNT(user_id)                AS null_user_id,
       COUNT(*) - COUNT(eval_set)               AS null_eval_set,
       COUNT(*) - COUNT(order_number)           AS null_order_number,
       COUNT(*) - COUNT(order_dow)              AS null_order_dow,
       COUNT(*) - COUNT(order_hour_of_day)      AS null_order_hour_of_day,
       COUNT(*) - COUNT(days_since_prior_order) AS null_days_since_prior_order
FROM raw.orders;

-- A3. the two line-item files
SELECT 'prior' AS file, COUNT(*) AS total_rows,
       COUNT(*) - COUNT(order_id) AS null_order_id, COUNT(*) - COUNT(product_id) AS null_product_id,
       COUNT(*) - COUNT(add_to_cart_order) AS null_add_to_cart_order, COUNT(*) - COUNT(reordered) AS null_reordered
FROM raw.order_products__prior
UNION ALL
SELECT 'train', COUNT(*), COUNT(*) - COUNT(order_id), COUNT(*) - COUNT(product_id),
       COUNT(*) - COUNT(add_to_cart_order), COUNT(*) - COUNT(reordered)
FROM raw.order_products__train;


-- ---------------------------------------------------------------------
-- B. Are all number columns really whole numbers?
--    The regex '^[0-9]+$' means "only digits". Any other value is counted.
-- ---------------------------------------------------------------------

-- B1. orders (days_since_prior_order is checked separately in C3)
SELECT
    SUM(CASE WHEN order_id          !~ '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_order_id,
    SUM(CASE WHEN user_id           !~ '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_user_id,
    SUM(CASE WHEN order_number      !~ '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_order_number,
    SUM(CASE WHEN order_dow         !~ '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_order_dow,
    SUM(CASE WHEN order_hour_of_day !~ '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_order_hour,
    SUM(CASE WHEN order_hour_of_day LIKE '0_'     THEN 1 ELSE 0 END) AS hour_with_leading_zero   -- e.g. '08'
FROM raw.orders;

-- B2. line items and products
SELECT 'prior' AS file,
       SUM(CASE WHEN order_id || product_id || add_to_cart_order || reordered !~ '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_numbers
FROM raw.order_products__prior
UNION ALL
SELECT 'train',
       SUM(CASE WHEN order_id || product_id || add_to_cart_order || reordered !~ '^[0-9]+$' THEN 1 ELSE 0 END)
FROM raw.order_products__train
UNION ALL
SELECT 'products',
       SUM(CASE WHEN product_id || aisle_id || department_id !~ '^[0-9]+$' THEN 1 ELSE 0 END)
FROM raw.products;


-- ---------------------------------------------------------------------
-- C. Value ranges (min / max / number of different values)
-- ---------------------------------------------------------------------

-- C1. orders
SELECT 'order_number' AS column_name, MIN(order_number::INT) AS min_value, MAX(order_number::INT) AS max_value,
       COUNT(DISTINCT order_number) AS distinct_values FROM raw.orders
UNION ALL SELECT 'order_dow', MIN(order_dow::INT), MAX(order_dow::INT), COUNT(DISTINCT order_dow) FROM raw.orders
UNION ALL SELECT 'order_hour_of_day', MIN(order_hour_of_day::INT), MAX(order_hour_of_day::INT),
                 COUNT(DISTINCT order_hour_of_day) FROM raw.orders
UNION ALL SELECT 'days_since_prior_order', MIN(days_since_prior_order::NUMERIC), MAX(days_since_prior_order::NUMERIC),
                 COUNT(DISTINCT days_since_prior_order) FROM raw.orders
UNION ALL SELECT 'user_id', MIN(user_id::INT), MAX(user_id::INT), COUNT(DISTINCT user_id) FROM raw.orders;

-- C2. line items
SELECT 'prior' AS file,
       MIN(add_to_cart_order::INT) AS min_cart_position, MAX(add_to_cart_order::INT) AS max_cart_position,
       MIN(reordered::INT) AS min_reordered, MAX(reordered::INT) AS max_reordered
FROM raw.order_products__prior
UNION ALL
SELECT 'train', MIN(add_to_cart_order::INT), MAX(add_to_cart_order::INT), MIN(reordered::INT), MAX(reordered::INT)
FROM raw.order_products__train;

-- C3. days_since_prior_order is stored with a decimal ("15.0"). Is it ever a real decimal?
SELECT COUNT(*) AS values_with_real_decimals
FROM raw.orders
WHERE days_since_prior_order::NUMERIC <> FLOOR(days_since_prior_order::NUMERIC);

-- C4. Is days_since_prior_order capped? (the top values)
SELECT days_since_prior_order::NUMERIC AS days, COUNT(*) AS orders
FROM raw.orders
WHERE days_since_prior_order IS NOT NULL
GROUP BY 1
ORDER BY 1 DESC
LIMIT 4;


-- ---------------------------------------------------------------------
-- D. Duplicates
-- ---------------------------------------------------------------------

-- D1. Duplicate keys (should all be 0)
SELECT 'aisles.aisle_id' AS key_checked,
       COUNT(*) - COUNT(DISTINCT aisle_id) AS duplicate_keys FROM raw.aisles
UNION ALL SELECT 'departments.department_id', COUNT(*) - COUNT(DISTINCT department_id) FROM raw.departments
UNION ALL SELECT 'products.product_id',       COUNT(*) - COUNT(DISTINCT product_id)    FROM raw.products
UNION ALL SELECT 'orders.order_id',           COUNT(*) - COUNT(DISTINCT order_id)      FROM raw.orders
UNION ALL SELECT 'prior (order_id, product_id)', COUNT(*) FROM (
            SELECT order_id, product_id FROM raw.order_products__prior
            GROUP BY order_id, product_id HAVING COUNT(*) > 1) d
UNION ALL SELECT 'train (order_id, product_id)', COUNT(*) FROM (
            SELECT order_id, product_id FROM raw.order_products__train
            GROUP BY order_id, product_id HAVING COUNT(*) > 1) d;

-- D2. Fully identical rows (should all be 0)
SELECT 'products' AS table_name, COUNT(*) - (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM raw.products) x) AS duplicate_rows
FROM raw.products
UNION ALL
SELECT 'orders', COUNT(*) - (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM raw.orders) x)
FROM raw.orders;


-- ---------------------------------------------------------------------
-- E. Extra checks: things a simple profile would not show
-- ---------------------------------------------------------------------

-- E1. eval_set values in orders (which orders have line items?)
SELECT eval_set, COUNT(*) AS orders, COUNT(DISTINCT user_id) AS users
FROM raw.orders
GROUP BY eval_set
ORDER BY orders DESC;

-- E2. Are the NULLs in days_since_prior_order ONLY on first orders?
SELECT (order_number = '1')              AS is_first_order,
       (days_since_prior_order IS NULL)  AS days_is_null,
       COUNT(*)                          AS orders
FROM raw.orders
GROUP BY 1, 2
ORDER BY 1, 2;

-- E3. Orders per user (used later to choose the customer segment limits)
WITH per_user AS (
    SELECT user_id, MAX(order_number::INT) AS n_orders, COUNT(*) AS n_rows
    FROM raw.orders
    GROUP BY user_id
)
SELECT COUNT(*)                                                    AS users,
       MIN(n_orders)                                               AS min_orders,
       PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY n_orders)      AS p25,
       PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY n_orders)      AS median,
       PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY n_orders)      AS p75,
       MAX(n_orders)                                               AS max_orders,
       SUM(CASE WHEN n_orders <> n_rows THEN 1 ELSE 0 END)         AS users_with_gaps_in_order_number
FROM per_user;

-- E4. Referential integrity: keys that do not exist in their parent table (should all be 0)
SELECT 'products.aisle_id not in aisles' AS check_name, COUNT(*) AS orphans
FROM raw.products p
WHERE NOT EXISTS (SELECT 1 FROM raw.aisles a WHERE a.aisle_id = p.aisle_id)
UNION ALL
SELECT 'products.department_id not in departments', COUNT(*)
FROM raw.products p
WHERE NOT EXISTS (SELECT 1 FROM raw.departments d WHERE d.department_id = p.department_id)
UNION ALL
SELECT 'prior.order_id not in orders', COUNT(*)
FROM raw.order_products__prior x
WHERE NOT EXISTS (SELECT 1 FROM raw.orders o WHERE o.order_id = x.order_id)
UNION ALL
SELECT 'train.order_id not in orders', COUNT(*)
FROM raw.order_products__train x
WHERE NOT EXISTS (SELECT 1 FROM raw.orders o WHERE o.order_id = x.order_id)
UNION ALL
SELECT 'prior.product_id not in products', COUNT(*)
FROM raw.order_products__prior x
WHERE NOT EXISTS (SELECT 1 FROM raw.products p WHERE p.product_id = x.product_id)
UNION ALL
SELECT 'train.product_id not in products', COUNT(*)
FROM raw.order_products__train x
WHERE NOT EXISTS (SELECT 1 FROM raw.products p WHERE p.product_id = x.product_id);

-- E5. Does each line-item file match its eval_set in orders?
SELECT 'prior file' AS file, o.eval_set, COUNT(DISTINCT x.order_id) AS orders, COUNT(*) AS line_items
FROM raw.order_products__prior x
JOIN raw.orders o ON o.order_id = x.order_id
GROUP BY o.eval_set
UNION ALL
SELECT 'train file', o.eval_set, COUNT(DISTINCT x.order_id), COUNT(*)
FROM raw.order_products__train x
JOIN raw.orders o ON o.order_id = x.order_id
GROUP BY o.eval_set;

-- E6. Order ids that appear in BOTH line-item files (0 = safe to stack them)
SELECT COUNT(DISTINCT t.order_id) AS orders_in_both_files
FROM raw.order_products__train t
WHERE EXISTS (SELECT 1 FROM raw.order_products__prior p WHERE p.order_id = t.order_id);

-- E7. Orders per eval_set that have NO line items at all
WITH orders_with_items AS (
    SELECT order_id FROM raw.order_products__prior
    UNION                                   -- UNION (not UNION ALL) keeps each order_id once
    SELECT order_id FROM raw.order_products__train
)
SELECT o.eval_set, COUNT(*) AS orders, COUNT(li.order_id) AS orders_with_items
FROM raw.orders o
LEFT JOIN orders_with_items li ON li.order_id = o.order_id
GROUP BY o.eval_set
ORDER BY o.eval_set;

-- E8. 'missing' / 'other' labels in the lookup tables, and how many products use them
SELECT d.department, a.aisle, COUNT(*) AS products
FROM raw.products p
JOIN raw.departments d ON d.department_id = p.department_id
JOIN raw.aisles a      ON a.aisle_id = p.aisle_id
WHERE d.department IN ('missing', 'other') OR a.aisle IN ('missing', 'other')
GROUP BY d.department, a.aisle
ORDER BY products DESC;

-- E9. Product-name quality
SELECT
    SUM(CASE WHEN product_name <> TRIM(product_name) THEN 1 ELSE 0 END) AS leading_or_trailing_space,
    SUM(CASE WHEN product_name LIKE '%' || CHR(160) THEN 1 ELSE 0 END)  AS ends_with_nonbreaking_space,
    SUM(CASE WHEN product_name LIKE '%  %' THEN 1 ELSE 0 END)            AS double_spaces,
    SUM(CASE WHEN product_name LIKE '%"%' THEN 1 ELSE 0 END)             AS has_double_quote,
    SUM(CASE WHEN product_name LIKE '%,%' THEN 1 ELSE 0 END)             AS has_comma,
    SUM(CASE WHEN POSITION('\' IN product_name) > 0 THEN 1 ELSE 0 END)   AS has_backslash,
    SUM(CASE WHEN LENGTH(product_name) < 3 THEN 1 ELSE 0 END)            AS shorter_than_3_chars,
    MAX(LENGTH(product_name))                                            AS longest_name,
    COUNT(*) - COUNT(DISTINCT product_name)                              AS exact_duplicate_names,
    COUNT(*) - COUNT(DISTINCT LOWER(TRIM(product_name)))                 AS duplicate_names_ignoring_case
FROM raw.products;

-- E10. Examples of names that differ only by upper/lower case
SELECT LOWER(TRIM(product_name)) AS name_lower,
       COUNT(*)                  AS products,
       STRING_AGG(product_id, ', ') AS product_ids
FROM raw.products
GROUP BY 1
HAVING COUNT(*) > 1
ORDER BY 2 DESC, 1
LIMIT 5;

-- E11. Examples of odd names (stray backslash or quotes)
SELECT product_id::INT AS product_id, product_name
FROM raw.products
WHERE POSITION('\' IN product_name) > 0 OR product_name LIKE '%"%'
ORDER BY 1
LIMIT 6;

-- E12. Products that were never ordered
SELECT COUNT(*) AS never_ordered
FROM raw.products p
WHERE NOT EXISTS (SELECT 1 FROM raw.order_products__prior x WHERE x.product_id = p.product_id)
  AND NOT EXISTS (SELECT 1 FROM raw.order_products__train x WHERE x.product_id = p.product_id);

-- E13. Basket checks on all line items
WITH line_items AS (
    SELECT order_id, add_to_cart_order::INT AS pos FROM raw.order_products__prior
    UNION ALL
    SELECT order_id, add_to_cart_order::INT FROM raw.order_products__train
),
baskets AS (
    SELECT order_id, COUNT(*) AS items, MIN(pos) AS min_pos, MAX(pos) AS max_pos
    FROM line_items
    GROUP BY order_id
)
SELECT COUNT(*)                                                   AS orders,
       MIN(items)                                                 AS min_basket,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY items)         AS median_basket,
       ROUND(AVG(items), 2)                                       AS avg_basket,
       PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY items)        AS p99_basket,
       MAX(items)                                                 AS max_basket,
       SUM(CASE WHEN items <> max_pos OR min_pos <> 1 THEN 1 ELSE 0 END) AS orders_with_gaps_in_cart_position
FROM baskets;

-- E14. The reordered flag on first orders (should always be 0)
SELECT x.reordered, COUNT(*) AS line_items
FROM raw.order_products__prior x
JOIN raw.orders o ON o.order_id = x.order_id
WHERE o.order_number = '1'
GROUP BY x.reordered;
