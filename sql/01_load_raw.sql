-- =====================================================================
-- STEP 1 - Load the six raw Kaggle files into PostgreSQL
-- =====================================================================
-- Before you run this file:
--   1. In pgAdmin create an empty database called  instacart
--      (right-click Databases > Create > Database), then open a
--      Query Tool on that database.
--   2. Put these files in the folder C:\instacart\raw
--        aisles.csv, departments.csv, products.csv, orders.csv,
--        order_products__prior.csv, order_products__train.csv
--        sample_users.csv   (from the data/ folder of this project)
--
-- Every column is loaded as TEXT on purpose. Nothing is converted
-- silently: step 3 (03_clean.sql) sets every data type itself, after
-- step 2 (02_inspect.sql) has shown what the values really look like.
--
-- Runs in about 2-3 minutes (order_products__prior has 32 million rows).
-- =====================================================================

DROP SCHEMA IF EXISTS raw CASCADE;
CREATE SCHEMA raw;

CREATE TABLE raw.aisles (
    aisle_id    TEXT,
    aisle       TEXT
);

CREATE TABLE raw.departments (
    department_id TEXT,
    department    TEXT
);

CREATE TABLE raw.products (
    product_id    TEXT,
    product_name  TEXT,
    aisle_id      TEXT,
    department_id TEXT
);

CREATE TABLE raw.orders (
    order_id               TEXT,
    user_id                TEXT,
    eval_set               TEXT,
    order_number           TEXT,
    order_dow              TEXT,
    order_hour_of_day      TEXT,
    days_since_prior_order TEXT
);

CREATE TABLE raw.order_products__prior (
    order_id          TEXT,
    product_id        TEXT,
    add_to_cart_order TEXT,
    reordered         TEXT
);

CREATE TABLE raw.order_products__train (
    order_id          TEXT,
    product_id        TEXT,
    add_to_cart_order TEXT,
    reordered         TEXT
);

-- The 25% customer sample used by the Power BI dashboard (see 04_sample_for_powerbi.sql)
CREATE TABLE raw.sample_users (
    user_id TEXT
);

-- COPY reads a CSV file straight into a table. HEADER skips the first line.
-- An empty field becomes NULL.
COPY raw.aisles                FROM 'C:/instacart/raw/aisles.csv'                WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.departments           FROM 'C:/instacart/raw/departments.csv'           WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.products              FROM 'C:/instacart/raw/products.csv'              WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.orders                FROM 'C:/instacart/raw/orders.csv'                WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.order_products__prior FROM 'C:/instacart/raw/order_products__prior.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.order_products__train FROM 'C:/instacart/raw/order_products__train.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.sample_users          FROM 'C:/instacart/raw/sample_users.csv'          WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

-- Quick check: rows loaded per table
SELECT 'aisles' AS table_name, COUNT(*) AS rows_loaded FROM raw.aisles
UNION ALL SELECT 'departments',           COUNT(*) FROM raw.departments
UNION ALL SELECT 'products',              COUNT(*) FROM raw.products
UNION ALL SELECT 'orders',                COUNT(*) FROM raw.orders
UNION ALL SELECT 'order_products__prior', COUNT(*) FROM raw.order_products__prior
UNION ALL SELECT 'order_products__train', COUNT(*) FROM raw.order_products__train
UNION ALL SELECT 'sample_users',          COUNT(*) FROM raw.sample_users;
-- Expected: 134 / 21 / 49,688 / 3,421,083 / 32,434,489 / 1,384,617 / 51,552
