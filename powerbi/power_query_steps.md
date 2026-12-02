# Loading the clean CSVs into Power BI Desktop

> The project file `InstacartDashboard.pbip` already contains all of these steps (queries, types, relationships, sort columns, measures). This file explains what was set up and why, and lets you redo it by hand in a blank report.

Do these steps once, in this order. Time: about 20 minutes, most of it waiting for `order_items.csv` (8.5 million rows, 258 MB) to load.

## 0. Before you load anything

1. Open Power BI Desktop with a blank report and save it straight away as `instacart_dashboard.pbix`.
2. File > Options and settings > Options > **Current file > Data Load**: untick **Auto date/time**. The data has no dates, and this setting only adds hidden tables.
3. In the same window, **Current file > Data Load**: untick **Autodetect new relationships after data is loaded**. You will create the three relationships by hand so you know exactly what is in the model.

## 1. Load the four files

For each file in `clean_data/`:

1. Home > Get data > Text/CSV > choose the file.
2. In the preview window check: File origin `65001: Unicode (UTF-8)`, Delimiter `Comma`.
3. Click **Transform Data** (not Load). The Power Query Editor opens.

Load them in this order, smallest first, so you can check each one quickly:
`customers.csv`, `products.csv`, `orders.csv`, `order_items.csv`.

The query names should be exactly `customers`, `products`, `orders`, `order_items` (right-click the query > Rename if needed). The DAX measures use these names.

## 2. Set the data types

Power Query adds a "Changed Type" step on its own. Check it against this table and fix any column that differs (click the icon left of the column name).

| Query | Whole Number | Text |
|---|---|---|
| customers | user_id, total_orders, segment_sort | customer_segment |
| products | product_id, is_unclassified | product_name, aisle, department |
| orders | order_id, user_id, order_number, order_dow, order_hour_of_day, hour_bucket_sort, days_since_prior_order, is_first_order, basket_size | eval_set, day_name, hour_bucket |
| order_items | order_id, user_id, product_id, add_to_cart_order, reordered | source |

Why this is safe on any computer: every number in these files is a whole number. There are no decimals and no dates, so regional settings (decimal comma vs decimal point) cannot break the import.

`days_since_prior_order` has empty cells for first orders. They must show as `null` in Power Query. Do not replace them with 0.

## 3. Remove columns you do not need

Fewer columns means a smaller file and a faster report.

| Query | Remove | Why |
|---|---|---|
| order_items | `source` | A text column on 8.5 million rows. The same information is in `orders[eval_set]` |
| orders | `eval_set` | Not used in any visual. Keep it only if you want to show prior vs train |

How: click the column header > right-click > Remove. Do not remove any id column, and keep `order_dow`, `hour_bucket_sort` and `segment_sort` because they are needed for sorting.

## 4. Load

Home > **Close & Apply**. Wait for all four tables to load.

Check the row counts in Table view (click a table, look at the bottom-left status bar):

| Table | Rows |
|---|---:|
| customers | 51,552 |
| products | 49,688 |
| orders | 838,724 |
| order_items | 8,535,406 |

If your computer struggles with 8.5 million rows: open `scripts/02_clean.py`, change `SAMPLE_FRAC = 0.25` to `0.10`, run it again and reload. Then run `04_powerbi_assets.py` again too, so `check_values.md` matches the smaller sample.

## 5. Create the relationships (Model view)

Drag from the first column to the second:

1. `order_items[order_id]` to `orders[order_id]`
2. `order_items[product_id]` to `products[product_id]`
3. `orders[user_id]` to `customers[user_id]`

Double-click each line and confirm: Cardinality **Many to one (*:1)**, Cross-filter direction **Single**, "Make this relationship active" ticked.

Do not connect `order_items[user_id]` to anything.

## 6. Column settings (Table view > select the column > Column tools)

**Sort by column** (so charts are in the right order, not alphabetical):

| Column | Sort by |
|---|---|
| orders[day_name] | orders[order_dow] |
| orders[hour_bucket] | orders[hour_bucket_sort] |
| customers[customer_segment] | customers[segment_sort] |

**Summarization = Don't summarize** for every numeric column that is a label or a key, otherwise Power BI will try to add them up when you drag them into a chart:

- orders: order_id, user_id, order_number, order_dow, order_hour_of_day, hour_bucket_sort, days_since_prior_order, is_first_order
- order_items: order_id, user_id, product_id, add_to_cart_order
- customers: user_id, segment_sort, total_orders
- products: product_id, is_unclassified

**Hide in report view** (right-click the column > Hide), to keep the field list short:

- all `order_id`, `user_id`, `product_id` columns
- order_dow, hour_bucket_sort, segment_sort

## 7. Add the measures

1. Home > Enter data > do not type anything > name the table `_Measures` > Load.
2. Select `_Measures`, then Modeling > New measure, and paste the measures from `measures.dax` one at a time. Set the format given in each comment.
3. When the first measure exists, hide the empty `Column1` of `_Measures`. The table then moves to the top of the field list with a calculator icon.

## 8. Quick test before building anything

Put a Card on the page with `[Total Orders]`. It must show **838,724**. Then check `[Total Customers]` = 51,552, `[Total Items]` = 8,535,406 and `[Reorder Rate]` = 59.1%. If these match `check_values.md`, the model is correct and you can start on the pages.
