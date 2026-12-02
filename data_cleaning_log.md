# Data cleaning log

Every number below was counted in PostgreSQL by the queries in `sql/02_inspect.sql`, `sql/03_clean.sql` (section 7) and `sql/04_sample_for_powerbi.sql`, not typed by hand.

## 1. Row counts before and after

| Table | Raw rows | Clean rows (full) | Rows in 25% sample | What changed |
|---|---:|---:|---:|---|
| departments | 21 | 21 | (merged into products) | renamed labels only |
| aisles | 134 | 134 | (merged into products) | renamed labels only |
| products | 49,688 | 49,688 | 49,688 | 493 names repaired, no rows removed |
| orders | 3,421,083 | 3,346,083 | 838,724 | 75,000 test orders removed |
| order_products__prior | 32,434,489 | | | merged into order_products |
| order_products__train | 1,384,617 | | | merged into order_products |
| order_products (merged) | 33,819,106 | 33,819,106 | 8,535,406 | no rows lost in the merge |
| customers (new) | | 206,209 | 51,552 | built from orders |

## 2. Issues found and how each was handled

| # | Issue found in step 2 (inspect) | Decision | Why |
|---|---|---|---|
| 1 | 75,000 orders with `eval_set = 'test'` have no line items (Kaggle kept them hidden) | Removed from `orders` | An order with no items inflates Total Orders and lowers Avg Basket Size. Orders went 3,421,083 -> 3,346,083 |
| 2 | 206,209 nulls in `days_since_prior_order` | Kept as null | They are exactly the first order of each customer, so there is no earlier order. Filling with 0 would wrongly lower the average |
| 3 | `days_since_prior_order` is capped at 30 (346,256 orders have exactly 30) | Kept, documented as "30 or more" | The real gap is unknown. Averages are therefore slightly understated |
| 4 | `order_hour_of_day` is text with leading zeros ("08") | Converted to whole number 0-23 | Needed for sorting and bucketing |
| 5 | `days_since_prior_order` is decimal (15.0) but never has decimals | Converted to whole number | Smaller and cleaner |
| 6 | Every column was loaded as text, so nothing was converted silently | Each column given the smallest type that fits (`SMALLINT`, `INTEGER`) | Correct sorting and maths, less memory in PostgreSQL and Power BI |
| 7 | 120 product names contain a stray backslash before a double quote, mostly inch signs (`6\" Cake`) | Backslash removed | Export artefact, looks broken in a table visual |
| 8 | 412 product names have double spaces or spaces at the edges (4 of them end with an invisible non-breaking space, `CHR(160)`) | Trimmed (normal and non-breaking spaces), and double spaces collapsed only where the name stays unique | For 37 products the double space is the only difference from another product (for example product 31720 "Organic  Whole Milk" vs 27845 "Organic Whole Milk"). Collapsing those would merge two products in every chart, so they keep it. In total 493 names changed and all 49,688 names are still unique |
| 9 | 100 product names repeat if upper/lower case is ignored | Not merged | They have different `product_id`s and may be different brands or sizes. Merging would be a guess |
| 10 | Department and aisle "missing": 1,258 products | Kept, renamed to "Unknown", flagged `is_unclassified = 1` | They are real purchases, so they stay in the totals. The flag lets a chart exclude them |
| 11 | Department and aisle "other": 548 products | Kept as "Other", flagged `is_unclassified = 1` | Same reason as above |
| 12 | Department and aisle names are lower case | First letter capitalised | Nicer chart labels only |
| 13 | 3 products were never ordered | Kept in `products` | Harmless in a dimension table. They simply never appear in a visual |
| 14 | Duplicates | None found, nothing removed | 0 duplicate keys and 0 duplicate rows in all six files |
| 15 | Orphan keys | None found | Every order_id, product_id, aisle_id and department_id has a parent row |
| 16 | The dataset does not say which weekday `order_dow = 0` is | Assumed 0 = Sunday ... 6 = Saturday | The usual reading of this dataset. It is an assumption, so say so if asked |

## 3. Helper columns added

| Column | Table | Rule |
|---|---|---|
| `source` | order_products | "prior" or "train", the file the row came from |
| `day_name` | orders | 0 = Sunday, 1 = Monday ... 6 = Saturday |
| `hour_bucket` | orders | Morning 06-11, Afternoon 12-16, Evening 17-21, Night 22-05 |
| `hour_bucket_sort` | orders | 1-4, so Power BI can sort the buckets in time order |
| `is_first_order` | orders | 1 when `order_number = 1`, else 0 |
| `basket_size` | orders | number of line items in the order |
| `total_orders` | customers | number of kept orders per customer |
| `customer_segment` | customers | New = 3-5 orders, Regular = 6-20, Loyal = 21+ |
| `segment_sort` | customers | 1-3, so Power BI can sort the segments |
| `is_unclassified` | products | 1 for department Unknown or Other |

### How the segment thresholds were chosen

Orders per customer after cleaning: min 3, 25th percentile 6, median 10, 75th percentile 20, max 100.
The cut points follow the quartiles: below the 25th percentile is New, the middle half is Regular, above the 75th percentile is Loyal.

| customer_segment   |   customers |   min_orders |   max_orders |
|:-------------------|------------:|-------------:|-------------:|
| New                |       49404 |            3 |            5 |
| Regular            |      107125 |            6 |           20 |
| Loyal              |       49680 |           21 |          100 |

Note: nobody in this dataset has fewer than 3 orders, so "New" means "fewest orders so far", not "first-time buyer".

## 4. The Power BI sample

- Method: 25% of `user_id`s (51,552 of 206,209) chosen at random once with a fixed seed (42), then ALL orders and ALL items of those customers are kept.
- The chosen ids are saved in `data/sample_users.csv`, so the sample, and every number in the dashboard, is the same on every run. `sql/04_sample_for_powerbi.sql` also shows how to draw a new random sample in SQL with `setseed()` and `ORDER BY random()`.
- Why customers and not rows: sampling rows would cut baskets in half and break reorder and segment figures.

| dataset    |   customers |   orders |   line_items |   avg_basket_size |   reorder_rate_pct |   avg_days_between_orders |
|:-----------|------------:|---------:|-------------:|------------------:|-------------------:|--------------------------:|
| Full data  |      206209 |  3346083 |     33819106 |             10.11 |              59.01 |                     10.97 |
| 25% sample |       51552 |   838724 |      8535406 |             10.18 |              59.07 |                     10.97 |

The sample matches the full data closely on every ratio, so the dashboard percentages can be trusted. Counts in the dashboard are about a quarter of the real totals.
