# Business insights

All numbers come from the **full cleaned data** (3,346,083 orders, 206,209 customers, 33,819,106 items). The file each number comes from is named under every insight, in `sql_results/`.

Limits to keep in mind: the data has no prices, no dates and no locations, so nothing here is about revenue, seasons or regions. `order_dow = 0` is read as Sunday, which is the usual assumption for this dataset but is not documented by Instacart.

---

## 1. Two days carry a third of the week

**Finding.** Sunday has 17.49% of all orders and Monday 17.23%, together 34.72%. The other five days sit between 12.47% (Thursday) and 13.69% (Tuesday). Within the day, 73.74% of orders are placed between 06:00 and 16:59 (Morning 33.12%, Afternoon 40.62%) and only 4.81% at night. The single busiest slot of the week is Monday at 10:00 (54,719 orders), followed by Sunday 13:00 to 15:00.

**Why it matters.** Demand is predictable and concentrated. Shopper and delivery capacity that is flat across the week will be short on Sunday and Monday and idle on Thursday.

**Recommendation.** Plan shopper shifts and delivery slots around Sunday afternoon and Monday morning, and move discounts or free-delivery offers to Wednesday and Thursday to pull some demand into the quiet days.

*Source: q02a_orders_by_day, q02b_orders_by_hour, q14_top10_day_hour_slots, q17_hour_bucket_summary*

## 2. Sunday baskets are the biggest, midweek baskets the smallest

**Finding.** The average basket is 11.16 items on Sunday and 10.75 on Saturday, against 9.34 on Wednesday and 9.45 on Thursday. A Sunday basket is about 19% larger than a Wednesday basket. By hour the basket barely moves (9.59 to 11.04 items).

**Why it matters.** Weekend orders look like the weekly stock-up, midweek orders like a top-up. The day of the week tells you more about basket size than the time of day does.

**Recommendation.** Show "stock up" bundles and multi-buy offers on Saturday and Sunday. Midweek, use a small "add 2 more items" incentive to lift the top-up basket.

*Source: q10a_basket_size_by_day, q10b_basket_size_by_hour*

## 3. Fresh food is the core of the business, and a small catalogue does most of the work

**Finding.** Produce is 29.24% of all items and Dairy eggs 16.65%, together 45.89%. The two aisles Fresh fruits (11.21%) and Fresh vegetables (10.55%) alone are 21.77% of items. 14 of the 15 most ordered products are produce, and Banana is in 14.68% of all orders. Across the catalogue, 790 products (1.59% of those ordered) make up 50% of items, and 4,559 products (9.18%) make up 80%.

**Why it matters.** An out-of-stock on a top fresh item touches a large share of orders, while most of the 49,685 ordered products hardly move.

**Recommendation.** Treat the top ~4,500 products as "never out of stock", with the tightest monitoring on fresh fruit, vegetables and milk. Review the long tail for products that can be delisted or held in lower quantities.

*Source: q05a_department_share, q05b_aisle_share, q03_top15_products_by_orders, q13_product_pareto*

## 4. Staples are bought again and again, household goods are not

**Finding.** The reorder rate is 67.02% in Dairy eggs, 65.37% in Beverages and 65.05% in Produce, but only 32.19% in Personal care, 34.74% in Pantry and 36.97% in International. Of the 15 products with the highest reorder rate (minimum 500 orders), 13 are milk or half-and-half, and all 15 sit between 83.73% and 86.14%. Staples also open the order: Banana is the first item in the cart 115,521 times, and Soda (33.05%) and Spring Water (30.10%) are the first item in about a third of the orders that contain them.

**Why it matters.** Habit items bring customers back and are the reason an order starts. Low-reorder departments are bought once and then forgotten, or bought elsewhere.

**Recommendation.** Put a one-tap "buy again" list of dairy, produce and drinks at the top of the app. For Personal care and Pantry, use reminders based on how long a product usually lasts ("time to restock?") rather than waiting for the customer to remember.

*Source: q06_reorder_rate_by_department, q04_top15_products_by_reorder_rate, q11_first_in_cart*

## 5. Loyalty is built in the first five orders

**Finding.** The share of reordered items rises with every order: 27.24% on the 2nd order, 38.63% on the 3rd, 50.33% on the 5th, 63.35% on the 10th and 73.56% on the 20th. The gain per order shrinks quickly: +11.39 points from the 2nd to the 3rd order, but only +1.65 points from the 9th to the 10th.

**Why it matters.** By the 5th order half of the basket is already repeat purchases, so the customer has a routine. Before that, the routine is still forming and the customer is easiest to lose.

**Recommendation.** Spend the onboarding budget on orders 2 to 5 (for example a small reward on each of them) instead of one large first-order discount.

*Source: q09_reorder_rate_by_order_number*

## 6. A quarter of the customers place almost 60% of the orders

**Finding.** Loyal customers (21 or more orders) are 24.09% of customers but place 58.88% of orders and buy 59.42% of items. They order every 7.69 days on average, against 15.63 days for Regular (6 to 20 orders) and 19.62 days for New (3 to 5 orders). Their reorder rate is 69.12%, against 47.13% and 27.06%. Basket size is almost the same in all three segments (10.20, 10.03 and 9.66 items).

**Why it matters.** Loyal customers do not buy more per order, they buy more often. Growth comes from order frequency, not from bigger baskets.

**Recommendation.** Protect the Loyal segment with priority delivery slots or a membership perk, and target Regular customers with frequency goals ("order 3 times this month") because moving them towards a weekly rhythm is worth more than upselling one basket.

*Source: q08_customer_segments*

## 7. Shopping is weekly, and a long gap is a warning sign

**Finding.** The most common single gap between two orders is 7 days (10.04% of repeat orders), and 50.92% of repeat orders come within 7 days of the previous one. Smaller peaks appear at 14, 21 and 28 days. 11.03% of repeat orders have a gap of 30 days or more. The longer the gap, the less familiar the basket: the reorder rate is 67.47% for gaps of 0 to 7 days, 64.43% for 8 to 14 days, 58.23% for 15 to 29 days and 45.82% for 30+ days.

**Why it matters.** Customers who slip out of the weekly rhythm come back with a basket that looks more like a new customer's. The habit is fading before the customer is gone.

**Recommendation.** Send a reminder with the previous basket on day 6 or 7, a second nudge at day 14, and a win-back offer before day 30 rather than after it.

*Source: q07_days_between_orders, q16_return_speed_vs_behaviour*

## 8. Organic products punch above their weight

**Finding.** Products with "organic" in the name are 5,036 of the 49,685 ordered products (about 10%), but they account for 31.51% of all items sold. Their reorder rate is 63.54%, against 56.92% for all other products. 11 of the 15 most ordered products are organic.

**Why it matters.** Organic shoppers are a large and more loyal part of demand. Note that this is based on the product name only, since the data has no organic flag.

**Recommendation.** Give organic produce its own shelf in the app and make sure an organic alternative is offered whenever the conventional product is out of stock, and the other way round.

*Source: q15_organic_vs_conventional, q03_top15_products_by_orders*
