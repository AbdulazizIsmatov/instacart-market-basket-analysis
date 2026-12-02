# Dashboard blueprint

> The dashboard is already built: open `InstacartDashboard/InstacartDashboard.pbip`. This file documents how every page is put together (visual types, fields, positions, formatting), so you can explain it, change it, or rebuild it by hand.

Four pages, built only with standard Power BI visuals: Card, Clustered column chart, Clustered bar chart, Donut chart, Line chart, Table, Matrix, Slicer, Text box and Button.

A picture of every page is in `mockups/`. They were drawn with Python from the same sample data, so the numbers in them are the numbers you should see. They are a target to copy, not Power BI screenshots, so small details (fonts, label positions) will look a little different in Power BI.

What was taken from your reference dashboard: purple gradient, rounded light cards, left sidebar with navigation and slicers, a KPI row on top, donuts, bars, columns and a detail table.
What was left out on purpose: custom visuals, maps, YoY/PY, sparklines, drill-down, bookmarks and the light/dark toggle.

## 1. Page setup (do this once, before the first visual)

| Setting | Value |
|---|---|
| Canvas | Format page > Canvas settings > Type 16:9 (1280 x 720) |
| Theme | View > Themes > Browse for themes > `theme.json` |
| Background | Format page > Canvas background > Image `background.png`, Image fit **Fit**, Transparency **0%** |
| Wallpaper | Format page > Wallpaper > Color `#4B1D8F`, Transparency 0% |
| Gridlines | View > tick **Gridlines** and **Snap to grid** while building |

`background.png` already contains the gradient and the dark sidebar panel, so you do not have to draw any shapes.

To place a visual exactly: select it > Format > General > Properties > Size and Position, and type the four numbers from the tables below.

## 2. The layout grid

Everything sits on the same grid, so every page lines up.

```
 x: 12      200  216                                                    1264
    +---------+   Page title (y 12)                          sample note
    |         |   +--------+ +--------+ +--------+ +--------+ +--------+   y 60
    | sidebar |   |  KPI   | |  KPI   | |  KPI   | |  KPI   | |  KPI   |   h 96
    |         |   +--------+ +--------+ +--------+ +--------+ +--------+
    |  nav    |   +--------------+ +--------------+ +--------------+       y 168
    |         |   |              | |              | |              |       h 264
    | slicers |   |    Row A     | |    Row A     | |    Row A     |
    |         |   +--------------+ +--------------+ +--------------+
    |         |   +--------------+ +--------------+ +--------------+       y 444
    |         |   |    Row B     | |    Row B     | |    Row B     |       h 264
    +---------+   +--------------+ +--------------+ +--------------+       ends 708
```

| Slot | X | Y | Width | Height |
|---|---:|---:|---:|---:|
| KPI 1 | 216 | 60 | 200 | 96 |
| KPI 2 | 428 | 60 | 200 | 96 |
| KPI 3 | 640 | 60 | 200 | 96 |
| KPI 4 | 852 | 60 | 200 | 96 |
| KPI 5 | 1064 | 60 | 200 | 96 |
| A1 / B1 (left third) | 216 | 168 / 444 | 341 | 264 |
| A2 / B2 (middle third) | 569 | 168 / 444 | 341 | 264 |
| A3 / B3 (right third) | 922 | 168 / 444 | 342 | 264 |
| Wide left (two thirds) | 216 | 168 / 444 | 694 | 264 |
| Wide right (two thirds) | 569 | 168 / 444 | 695 | 264 |
| Half left | 216 | 168 / 444 | 518 | 264 |
| Half right | 746 | 168 / 444 | 518 | 264 |

Gap between all cards: 12 px.

## 3. Sidebar and header (same on every page)

Build these on page 1. When you duplicate the page they come along.

| # | Visual | X | Y | W | H | Content and formatting |
|---|---|---:|---:|---:|---:|---|
| S1 | Text box | 24 | 20 | 164 | 64 | Line 1 "Instacart" Segoe UI Semibold 16 white. Line 2 "Basket Analysis" Segoe UI 10, colour `#D9CCF5` |
| S2 | Four buttons (Insert > Buttons > Blank), one per page | 24 | 100, 140, 180, 220 | 164 | 32 | Each button: Style > Text on, the page name, white 10 pt. Icon, Outline and Fill off. Action on, Type **Page navigation**, Destination = that page. On each page the button of the current page gets a background `#8E6BF0` with rounded corners 8 and bold text |
| S3 | Slicer | 24 | 270 | 164 | 130 | Field `customers[customer_segment]`. Slicer settings > Style **Vertical list**. Header on, text "Customer Segment" |
| S4 | Slicer | 24 | 408 | 164 | 160 | Field `orders[hour_bucket]`. Style **Vertical list**. Header text "Time of Day" |
| S5 | Slicer | 24 | 576 | 164 | 66 | Field `products[department]`. Style **Dropdown**. Header text "Department" |
| S6 | Text box | 24 | 650 | 164 | 50 | "Based on a 25% random sample of customers" Segoe UI 8, colour `#D9CCF5` |
| H1 | Text box | 216 | 10 | 600 | 44 | The page name, Segoe UI Semibold 18, white |

The theme already makes slicers and text boxes transparent with white text. If a slicer still shows a light background, turn it off in Format > General > Effects > Background.

Optional pill look for S3 and S4: change the slicer Style to **Tile**. If the tiles do not stack neatly in one column, go back to Vertical list. It is not worth more than a few minutes.

### Slicer sync

After all four pages exist: View > **Sync slicers**. Select each slicer in turn and tick both columns (sync and visible) for all four pages.

| Slicer | Overview | Products | Customers | Shopping Time |
|---|---|---|---|---|
| Customer Segment | synced, visible | synced, visible | synced, visible | synced, visible |
| Time of Day | synced, visible | synced, visible | synced, visible | synced, visible |
| Department | synced, visible | synced, visible | synced, visible | synced, visible |

## 4. Formatting rules for all visuals

- **Title:** on for every chart and table, text as given below. The theme sets the font and colour. Cards are the exception: their label is the title.
- **Cards:** use the classic **Card** visual, one measure each. Category label on. If your Power BI only offers the new Card visual, use it with one measure and turn on the label.
- **Axis titles:** off, unless stated. The chart title already says what the axis is.
- **Data labels:** on for bar, column and donut charts with 10 or fewer bars. Off for the 24-hour and 31-day column charts.
- **Value axis:** off on bar and column charts that have data labels. It removes clutter.
- **Gridlines:** off, except on the line chart.
- **Legend:** off on donuts. Use detail labels "Category, percent of total" instead.
- **Colours:** leave the theme colours. One colour per chart, except donuts.

## 5. Page 1 - Overview

Purpose: the whole business in one screen. Mockup: `mockups/page1_overview.png`

| Slot | Visual | Fields | Sort / filter | Title |
|---|---|---|---|---|
| KPI 1 | Card | `[Total Orders]` | | label "Total Orders" |
| KPI 2 | Card | `[Total Customers]` | | |
| KPI 3 | Card | `[Total Items]` | | |
| KPI 4 | Card | `[Avg Basket Size]` | | |
| KPI 5 | Card | `[Reorder Rate]` | | |
| A1 | Clustered column chart | X-axis `orders[day_name]`, Y-axis `[Total Orders]` | Sort by day_name ascending (More options > Sort axis > day_name). It follows the Sort-by column, so Sunday is first | Orders by Day of Week |
| A2 | Donut chart | Legend `customers[customer_segment]`, Values `[Total Orders]` | | Orders by Customer Segment |
| A3 | Clustered bar chart | Y-axis `products[department]`, X-axis `[Total Items]` | Sort by Total Items descending. Filters pane > department > Filter type **Top N**, Show items Top **10**, By value `[Total Items]` | Top 10 Departments by Items |
| Wide left, row B | Table | `products[product_name]`, `products[department]`, `[Total Orders]`, `[Reorder Rate]` | Click the Total Orders header to sort descending. Rename columns in the Columns well: Product, Department, Orders, Reorder Rate. Format > Totals off | Top Products |
| B3 | Donut chart | Legend `orders[hour_bucket]`, Values `[Total Orders]` | | Orders by Time of Day |

Card display units: set to **None** for all cards (Format > Callout value > Display units), so they show 838,724 and not 839K.

## 6. Page 2 - Products

Purpose: what sells and what gets bought again. Mockup: `mockups/page2_products.png`

| Slot | Visual | Fields | Sort / filter | Title |
|---|---|---|---|---|
| KPI 1 | Card | `[Products Ordered]` | | |
| KPI 2 | Card | `[Total Items]` | | |
| KPI 3 | Card | `[Reordered Items]` | | |
| KPI 4 | Card | `[Reorder Rate]` | | |
| KPI 5 | Card | `[Avg Basket Size]` | | |
| A1 | Clustered bar chart | Y-axis `products[product_name]`, X-axis `[Total Orders]` | Sort by Total Orders descending. Top N **10** on product_name by `[Total Orders]` | Top 10 Products by Orders |
| A2 | Clustered bar chart | Y-axis `products[department]`, X-axis `[Reorder Rate]` | Sort by Reorder Rate descending. Top N **10** on department by `[Total Items]` (the 10 biggest departments, ranked by reorder rate) | Reorder Rate by Department (10 largest) |
| A3 | Donut chart | Values `[Reordered Items]` and `[First-Time Items]`. Leave Legend empty: two measures give two slices | | Reordered vs First-Time Items |
| B1 | Clustered bar chart | Y-axis `products[aisle]`, X-axis `[Total Items]` | Sort by Total Items descending. Top N **10** on aisle by `[Total Items]` | Top 10 Aisles by Items |
| Wide right, row B | Table | `products[product_name]`, `products[aisle]`, `products[department]`, `[Total Orders]`, `[Reorder Rate]`, `[% of Total Items]` | Sort by Total Orders descending. Rename columns: Product, Aisle, Department, Orders, Reorder Rate, % of Items. Totals off | Product Details |

Optional extra column for the table: `[First in Cart Items]` shows how often a product opens the order.

Tip: click a bar in A1 or B1 and the table filters to that product or aisle. That is the built-in cross-filtering, and it replaces the "Product Search" page of the reference dashboard.

## 7. Page 3 - Customers

Purpose: who the customers are and how loyalty builds. Mockup: `mockups/page3_customers.png`

| Slot | Visual | Fields | Sort / filter | Title |
|---|---|---|---|---|
| KPI 1 | Card | `[Total Customers]` | | |
| KPI 2 | Card | `[Avg Orders per Customer]` | | |
| KPI 3 | Card | `[Avg Days Between Orders]` | | |
| KPI 4 | Card | `[Reorder Rate]` | | |
| KPI 5 | Card | `[Loyal Share of Orders]` | | |
| A1 | Donut chart | Legend `customers[customer_segment]`, Values `[Total Customers]` | | Customers by Segment |
| A2 | Clustered column chart | X-axis `customers[customer_segment]`, Y-axis `[Reorder Rate]` | Sort axis by customer_segment ascending (New, Regular, Loyal) | Reorder Rate by Segment |
| A3 | Clustered column chart | X-axis `customers[customer_segment]`, Y-axis `[Avg Days Between Orders]` | Same sort as A2 | Avg Days Between Orders by Segment |
| Half left, row B | Clustered column chart | X-axis `orders[days_since_prior_order]`, Y-axis `[Repeat Orders]` | Format > X-axis > Type **Categorical**. Sort axis by days_since_prior_order ascending. Data labels off. `[Repeat Orders]` is blank for first orders, so no "(Blank)" bar appears and no visual filter is needed | Orders by Days Since Previous Order (30 = 30 or more) |
| Half right, row B | Line chart | X-axis `orders[order_number]`, Y-axis `[Reorder Rate (First 30 Orders)]` | X-axis title on: "Order number". Y-axis on, start 0. The measure returns blank after order 30, so the line stops there without a visual filter | Reorder Rate by Order Number (first 30 orders) |

The mockup shades the area under the line. The dashboard uses a plain line chart.

## 8. Page 4 - Shopping Time

Purpose: when customers shop. Mockup: `mockups/page4_shopping_time.png`

| Slot | Visual | Fields | Sort / filter | Title |
|---|---|---|---|---|
| KPI 1 | Card | `[Total Orders]` | | |
| KPI 2 | Card | `[Total Items]` | | |
| KPI 3 | Card | `[Avg Basket Size]` | | |
| KPI 4 | Card | `[Weekend Share of Orders]` | | |
| KPI 5 | Card | `[Avg Days Between Orders]` | | |
| Wide left, row A | Clustered column chart | X-axis `orders[order_hour_of_day]`, Y-axis `[Total Orders]` | X-axis Type **Categorical**, sort axis by order_hour_of_day ascending. Data labels off | Orders by Hour of Day |
| A3 | Clustered bar chart | Y-axis `orders[hour_bucket]`, X-axis `[Avg Basket Size]` | Sort axis by hour_bucket ascending (Morning first) | Avg Basket Size by Time of Day |
| Half left, row B | Matrix | Rows `orders[day_name]`, Columns `orders[hour_bucket]`, Values `[Total Orders]` | Format > Cell elements > Background color **on** > Format style Gradient, lowest `#EDE5FA`, highest `#9B74E0`. Row subtotals and Column subtotals off | Orders by Day and Time of Day |
| Half right, row B | Clustered column chart | X-axis `orders[day_name]`, Y-axis `[Avg Basket Size]` | Sort axis by day_name ascending | Avg Basket Size by Day of Week |

## 9. Build order and time plan (only if you rebuild it by hand)

| Step | What | Time |
|---|---|---:|
| 1 | Load data, types, relationships, column settings (`power_query_steps.md`) | 40 min |
| 2 | Paste the 19 measures and set their formats | 30 min |
| 3 | Page setup, theme, background, sidebar and header on page 1 | 40 min |
| 4 | Page 1 visuals | 50 min |
| 5 | Duplicate page 1 three times, rename the pages, change the titles | 10 min |
| 6 | Page 2 visuals | 45 min |
| 7 | Page 3 visuals | 45 min |
| 8 | Page 4 visuals | 40 min |
| 9 | Sync slicers, check numbers against `check_values.md`, polish alignment | 40 min |
| | **Total** | **about 5 h 40 min** |

Fast way to do steps 6 to 8: on a duplicated page, select a visual, change its type and swap the fields. Size, position and formatting stay.

## 10. Final checks

1. With no slicer selected, every card matches `check_values.md`.
2. Select Department = Produce: Total Orders shows 629,090 and Avg Days Between Orders shows 10.85.
3. Select Customer Segment = Loyal: "Loyal Share of Orders" shows 100.0%. Select New: it shows blank. That is KEEPFILTERS working.
4. Days are in the order Sunday to Saturday, time of day is Morning to Night, segments are New, Regular, Loyal.
5. A slicer choice made on one page is still there on the other three pages.
6. Every chart and table has a title, and nothing overlaps the sidebar.
