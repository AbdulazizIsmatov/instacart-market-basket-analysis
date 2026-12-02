# Power BI data model

## Tables to load (all from `clean_data/`, 25% customer sample)

| Table | Role | Grain (one row is...) | Rows | Key |
|---|---|---|---:|---|
| `order_items` | Fact | one product in one order | 8,535,406 | (order_id, product_id) |
| `orders` | Order dimension | one order | 838,724 | order_id |
| `customers` | Customer dimension | one customer | 51,552 | user_id |
| `products` | Product dimension | one product | 49,688 | product_id |

Aisles and departments are not loaded as separate tables. Their names are already merged into `products`, which keeps the model flat and easy to explain.

## Columns

**order_items** (fact)
| Column | Type | Use |
|---|---|---|
| order_id | Whole number | key to `orders`, counted for Total Orders |
| user_id | Whole number | counted for Total Customers (no relationship on it) |
| product_id | Whole number | key to `products` |
| add_to_cart_order | Whole number | position in the cart, 1 = first item |
| reordered | Whole number | 1 = bought before by this customer, 0 = first time |
| source | Text | prior / train. Not needed in Power BI, remove it in Power Query |

**orders**
| Column | Type | Use |
|---|---|---|
| order_id | Whole number | primary key |
| user_id | Whole number | key to `customers` |
| eval_set | Text | prior / train. Optional, can be removed |
| order_number | Whole number | 1 = the customer's first order |
| order_dow | Whole number | 0-6, used only to sort `day_name` |
| day_name | Text | Sunday ... Saturday |
| order_hour_of_day | Whole number | 0-23 |
| hour_bucket | Text | Morning, Afternoon, Evening, Night |
| hour_bucket_sort | Whole number | 1-4, used only to sort `hour_bucket` |
| days_since_prior_order | Whole number | blank for first orders, 30 means 30 or more |
| is_first_order | Whole number | 1 / 0 |
| basket_size | Whole number | items in the order |

**customers**
| Column | Type | Use |
|---|---|---|
| user_id | Whole number | primary key |
| total_orders | Whole number | orders per customer |
| customer_segment | Text | New (3-5 orders), Regular (6-20), Loyal (21+) |
| segment_sort | Whole number | 1-3, used only to sort `customer_segment` |

**products**
| Column | Type | Use |
|---|---|---|
| product_id | Whole number | primary key |
| product_name | Text | |
| aisle | Text | 134 aisles |
| department | Text | 21 departments, including Unknown and Other |
| is_unclassified | Whole number | 1 for department Unknown or Other |

## Relationships

| From (many side) | To (one side) | Cardinality | Cross-filter direction | Active |
|---|---|---|---|---|
| `order_items[order_id]` | `orders[order_id]` | Many to one (*:1) | Single | Yes |
| `order_items[product_id]` | `products[product_id]` | Many to one (*:1) | Single | Yes |
| `orders[user_id]` | `customers[user_id]` | Many to one (*:1) | Single | Yes |

Do **not** create a relationship on `order_items[user_id]`. Customers already reach the items through `orders`. A second path would be ambiguous and Power BI would make one of them inactive.

## Diagram

```
   +----------------+           +------------------+
   |   customers    |           |     products     |
   |----------------|           |------------------|
   | user_id   (PK) |           | product_id  (PK) |
   | total_orders   |           | product_name     |
   | customer_segment           | aisle            |
   | segment_sort   |           | department       |
   +-------+--------+           | is_unclassified  |
           | 1                  +---------+--------+
           |                              | 1
           | *                            |
   +-------+--------+                     |
   |     orders     |                     |
   |----------------|                     |
   | order_id  (PK) |                     |
   | user_id   (FK) |                     |
   | order_number   |                     |
   | day_name       |                     |
   | hour_bucket    |                     |
   | days_since_... |                     |
   | basket_size    |                     |
   +-------+--------+                     |
           | 1                            |
           |                              |
           | *                            | *
   +-------+------------------------------+--------+
   |               order_items  (FACT)             |
   |-----------------------------------------------|
   | order_id (FK) | product_id (FK) | user_id     |
   | add_to_cart_order | reordered                 |
   +-----------------------------------------------+

   Filters flow downwards along the arrows:  one side  ->  many side
```

## How to describe this schema

It is a star schema with one small extension:

- **Fact:** `order_items`. Every measure counts or sums rows of this table.
- **Dimensions:** `products` and `orders` connect straight to the fact. `orders` holds everything about when the order happened and which order it was.
- **Extension:** `customers` connects to `orders`, not to the fact. That one extra step is called a snowflake. It is kept because the segment is a property of the customer, and storing it once per customer (51,552 rows) is cleaner than repeating it on 838,724 orders.

All relationships are one-to-many with a single filter direction, which is the safest setup in Power BI.

## Two consequences worth knowing

1. **A product slicer does not filter the `orders` table.** Filters flow from `products` down to `order_items`, not back up to `orders`. That is why Total Orders and Total Customers are counted on the fact table (`DISTINCTCOUNT(order_items[order_id])`), so they react to every slicer. Only one measure needs a column from `orders` (Avg Days Between Orders), and it turns on both-direction filtering inside the measure with `CROSSFILTER`. See `measures.dax`.

2. **Avg Basket Size changes meaning under a product filter.** With Department = Produce it shows "produce items per order that contains produce" (3.95), not the size of the whole basket. That is correct behaviour, but be ready to explain it.

## Small things to know

- Power BI ignores upper/lower case in text. About 100 products have names that differ only by case (for example "Green Tea With Ginseng and Honey"), and Power BI will show each pair as one row in a visual. Their volume is tiny and it does not change any total.
- The model also has an empty `_Measures` table that only holds the 19 measures, and a text parameter `DataFolder` with the folder of the four CSV files.
- 3 products were never ordered and about 2,400 more were not ordered by the sampled customers. They sit in `products` but never appear in a visual. "Products Ordered" (47,284) counts only products with sales.
