# Instacart Market Basket Analysis

An end-to-end data analysis project on 3.3 million grocery orders: loading, inspection, cleaning and 21 business questions all done in PostgreSQL, and a four-page Power BI dashboard.

**Tools:** PostgreSQL (SQL: CTEs, window functions, constraints), Power BI Desktop (DAX, Power Query)

**Author:** Abdulaziz Ismatov

## Dashboard

**Download the dashboard:** [instacart_dashboard.pbix](https://github.com/AbdulazizIsmatov/instacart-market-basket-analysis/releases/latest). Open it in Power BI Desktop. The data is already inside, so there is nothing to refresh.

Four pages with a shared sidebar for navigation and three slicers (customer segment, time of day, department) that stay in sync across pages.
<table>
  <tr>
    <td align="center"><b>Overview</b><br><img src="screenshots/page1_overview.png" width="420"></td>
    <td align="center"><b>Products</b><br><img src="screenshots/page2_products.png" width="420"></td>
  </tr>
  <tr>
    <td align="center"><b>Customers</b><br><img src="screenshots/page3_customers.png" width="420"></td>
    <td align="center"><b>Shopping Time</b><br><img src="screenshots/page4_shopping_time.png" width="420"></td>
  </tr>
</table>

|Page|Question it answers|
|-|-|
|Overview|How big is the business and what does a typical week look like?|
|Products|What sells, and what do customers buy again?|
|Customers|Who are the customers and how does loyalty build up?|
|Shopping Time|When do customers shop, and when are baskets largest?|

> \*\*The dashboard is based on a sample.\*\* It uses a 25% random sample of customers (51,552 customers, 838,724 orders, 8,535,406 items), chosen with a fixed seed of 42. Customers were sampled, not rows: every chosen customer keeps all orders and items, so baskets, reorder behaviour and segments are not distorted. Rates and averages match the full data closely (reorder rate 59.07% vs 59.01%, basket size 10.18 vs 10.11). Counts are about a quarter of the real totals. The SQL analysis and all insights below use the \*\*full\*\* data.

## Key findings (full data)

|Metric|Value|
|-|-:|
|Orders|3,346,083|
|Customers|206,209|
|Items sold|33,819,106|
|Average basket size|10.11 items|
|Reorder rate|59.01%|
|Average days between orders|10.97|

1. **Two days carry a third of the week.** Sunday and Monday hold 34.72% of all orders.
2. **Weekend baskets are bigger.** A Sunday basket (11.16 items) is about 19% larger than a Wednesday basket (9.34).
3. **Fresh food is the core.** Produce and Dairy eggs are 45.89% of all items, and 9.18% of products make up 80% of items sold.
4. **Staples are bought again.** Reorder rate ranges from 67.02% (Dairy eggs) to 32.19% (Personal care).
5. **Loyalty is built in the first five orders.** Reorder rate climbs from 27.24% on the 2nd order to 50.33% on the 5th and 73.56% on the 20th.
6. **A quarter of customers place almost 60% of orders.** Loyal customers are 24.09% of customers and place 58.88% of orders.
7. **Shopping is weekly.** 50.92% of repeat orders come within 7 days. After a gap of 30+ days the reorder rate drops to 45.82%.
8. **Organic products punch above their weight.** About 10% of the catalogue, 31.51% of items sold.

Each finding comes with the reason it matters and a recommendation in [`insights.md`](insights.md).

## How the project is built

Everything from the raw files to the insights is SQL, run in PostgreSQL.

|Step|What happens|Where|
|-|-|-|
|1. Load|The six raw CSV files loaded with `COPY`, every column as text so nothing is converted silently|[`sql/01\_load\_raw.sql`](sql/01_load_raw.sql)|
|2. Inspect|Nulls, number formats, value ranges, duplicates and key integrity for all six files, read-only|[`sql/02\_inspect.sql`](sql/02_inspect.sql)|
|3. Clean|Fix types, handle nulls, merge the two line-item files, add helper columns, build customer segments, add primary and foreign keys, run quality checks|[`sql/03\_clean.sql`](sql/03_clean.sql), [`data\_cleaning\_log.md`](data_cleaning_log.md)|
|4. Sample|25% customer sample as a star schema, exported as four CSV files for Power BI|[`sql/04\_sample\_for\_powerbi.sql`](sql/04_sample_for_powerbi.sql)|
|5. Analyse|21 commented queries (CTEs, window functions) on the full data, each saved as a view and exported to CSV|[`sql/05\_analysis.sql`](sql/05_analysis.sql), `sql\_results/`|
|6. Check|The dashboard's measures recalculated in SQL, to verify every card and chart|[`sql/06\_dashboard\_check\_values.sql`](sql/06_dashboard_check_values.sql)|
|7. Insights|8 findings, each backed by a query result|[`insights.md`](insights.md)|
|8. Dashboard|Star-schema model, 19 DAX measures, 4 report pages|`powerbi/InstacartDashboard/`|

### Cleaning decisions

|Issue found|Decision|
|-|-|
|75,000 "test" orders have no items|Removed (3,421,083 to 3,346,083 orders)|
|206,209 nulls in `days\_since\_prior\_order`|Kept as null. They are first orders, and filling with 0 would lower the average|
|`days\_since\_prior\_order` is capped at 30|Kept and read as "30 or more"|
|Hour of day stored as text ("08")|Converted to a whole number|
|493 product names with stray backslashes or extra spaces (including invisible non-breaking spaces)|Repaired, all names still unique|
|Departments and aisles "missing" and "other" (0.34% of items)|Kept, renamed Unknown / Other, flagged `is\_unclassified`|
|Duplicates and orphan keys|None found|

Customer segments come from the quartiles of orders per customer: **New** 3-5 orders, **Regular** 6-20, **Loyal** 21+. Nobody in the data has fewer than 3 orders, so "New" means the customers with the fewest orders, not first-time buyers.

### Data model

```
customers (1) ----< (\*) orders (1) ----< (\*) order\_items (\*) >---- (1) products
```

One fact table (`order\_items`, one row per product in an order) and three dimensions. All relationships are one-to-many with a single filter direction. Details and the reasoning are in [`powerbi/data\_model.md`](powerbi/data_model.md), the measures in [`powerbi/measures.dax`](powerbi/measures.dax).

## The data

[Instacart Market Basket Analysis](https://www.kaggle.com/c/instacart-market-basket-analysis) (Kaggle): six CSV files with about 3.4 million orders from about 206,000 customers. The raw and cleaned data files are not in this repository because of their size. The SQL files below recreate them.

What the data does **not** contain: calendar dates, prices and geography. Nothing in this project invents them. Time analysis uses only day of week (0-6), hour of day (0-23) and days since the previous order.

Assumption: `order\_dow = 0` is treated as Sunday. This is the usual reading of the dataset, but Instacart does not document it.

## How to run it

You need PostgreSQL (version 13 or newer) with pgAdmin, and Power BI Desktop (September 2025 or newer).

**1. Recreate the data**

1. Create the folders `C:\\instacart\\raw`, `C:\\instacart\\clean\_data` and `C:\\instacart\\sql\_results`.
2. Put the six Kaggle CSV files and `data/sample\_users.csv` from this repository in `C:\\instacart\\raw`.
3. In pgAdmin, create a database called `instacart` and open a Query Tool on it.
4. Open and run the files in `sql/` in order, `01` to `06`.

Together they take about 10 minutes and need about 5 GB of disk space. Step 4 writes the four Power BI files to `C:\\instacart\\clean\_data`, step 5 writes the query results to `C:\\instacart\\sql\_results`. The sample is fixed, so the numbers are identical on every run.

If `COPY` says "Permission denied", the PostgreSQL service cannot read that folder. Keep the files directly under `C:\\instacart`, not in Desktop or Documents.

**2. Open the dashboard**

The quickest way: download `instacart_dashboard.pbix` from the [Releases page](https://github.com/AbdulazizIsmatov/instacart-market-basket-analysis/releases/latest) and open it in Power BI Desktop. The data is already inside.

To rebuild it from your own database instead: check that the four files are in `C:\instacart\clean_data`, open `powerbi/InstacartDashboard/InstacartDashboard.pbip`, and click **Refresh** on the Home tab. If your files are in another folder: Home > Transform data > Edit parameters > `DataFolder`.


## Project structure

```
README.md                    this file
data\_cleaning\_log.md         every issue found, the decision, before/after row counts
insights.md                  8 business insights with numbers and recommendations
data/sample\_users.csv        the 51,552 customer ids in the 25% sample
sql/
  01\_load\_raw.sql            load the six raw CSV files (all columns as text)
  02\_inspect.sql             read-only profile of the raw data
  03\_clean.sql               cleaning, helper columns, segments, keys, quality checks
  04\_sample\_for\_powerbi.sql  25% customer sample, exported as 4 CSV files for Power BI
  05\_analysis.sql            21 commented business queries, exported to sql\_results/
  06\_dashboard\_check\_values.sql  the dashboard numbers recalculated in SQL
sql\_results/                 one CSV per query
screenshots/                 dashboard pages
powerbi/
  data\_model.md              tables, relationships, schema diagram
  measures.dax               the 19 DAX measures
  dashboard\_blueprint.md     every visual: type, fields, position, formatting
  power\_query\_steps.md       how the data is loaded and typed
  check\_values.md            expected value of every card and chart
  theme.json, background.png purple theme and page background
```
AI assistants (Claude, Gemini) were used for guidance, debugging and drafting. I reviewed, ran and verified all queries, measures and findings myself

## Limitations

* No prices, so "top products" means most ordered, not highest revenue.
* No dates, so there is no trend over time and no seasonality.
* The "organic" split uses the product name only.
* The gap between orders is capped at 30 days, so the true average gap is somewhat higher than 10.97.

