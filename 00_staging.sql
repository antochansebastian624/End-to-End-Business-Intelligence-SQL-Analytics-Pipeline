-- Staging and core marts. Each one-to-many table is aggregated to order grain
-- BEFORE joining, so items x payments x reviews cannot fan out revenue.
CREATE OR REPLACE TABLE items_by_order AS
SELECT order_id,
       SUM(price)         AS revenue,
       SUM(freight_value) AS freight,
       COUNT(*)           AS items
FROM raw_order_items
GROUP BY order_id;

CREATE OR REPLACE TABLE review_by_order AS
SELECT order_id, review_score, review_creation_date
FROM raw_order_reviews
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY order_id
    ORDER BY review_answer_timestamp DESC, review_id) = 1;

CREATE OR REPLACE TABLE payment_by_order AS
SELECT order_id, payment_type, payment_installments
FROM raw_order_payments
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY order_id
    ORDER BY payment_value DESC, payment_sequential) = 1;

-- Main category = category with the highest item value in the order.
CREATE OR REPLACE TABLE category_by_order AS
WITH c AS (
    SELECT i.order_id,
           COALESCE(t.product_category_name_english, p.product_category_name, 'unknown') AS category,
           SUM(i.price) AS value
    FROM raw_order_items i
    LEFT JOIN raw_products p USING (product_id)
    LEFT JOIN raw_category_translation t USING (product_category_name)
    GROUP BY 1, 2
)
SELECT order_id, category
FROM c
QUALIFY ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY value DESC, category) = 1;

-- One row per delivered order with items.
CREATE OR REPLACE TABLE fct_orders AS
SELECT o.order_id,
       c.customer_unique_id                    AS customer_id,
       c.customer_state                        AS state,
       o.order_purchase_timestamp              AS purchased_at,
       CAST(o.order_purchase_timestamp AS DATE) AS order_date,
       CAST(date_trunc('month', o.order_purchase_timestamp) AS DATE) AS order_month,
       CAST(o.order_delivered_customer_date AS DATE)  AS delivered_date,
       CAST(o.order_estimated_delivery_date AS DATE)  AS promised_date,
       date_diff('day', o.order_purchase_timestamp, o.order_delivered_carrier_date)     AS handling_days,
       date_diff('day', o.order_delivered_carrier_date, o.order_delivered_customer_date) AS transit_days,
       i.revenue, i.freight, i.items,
       r.review_score,
       CAST(r.review_creation_date AS DATE)    AS review_date,
       p.payment_type,
       k.category
FROM raw_orders o
JOIN raw_customers c        USING (customer_id)
JOIN items_by_order i       USING (order_id)
LEFT JOIN review_by_order r USING (order_id)
LEFT JOIN payment_by_order p USING (order_id)
LEFT JOIN category_by_order k USING (order_id)
WHERE o.order_status = 'delivered';

CREATE OR REPLACE TABLE dim_customer AS
WITH ranked AS (
    SELECT *, MIN(order_date) OVER (PARTITION BY customer_id) AS first_date
    FROM fct_orders
)
SELECT customer_id,
       CAST(date_trunc('month', first_date) AS DATE) AS cohort_month,
       first_date,
       -- a "repeat" is a later calendar day: same-day orders are usually split carts
       MIN(order_date) FILTER (WHERE order_date > first_date) AS repeat_date,
       COUNT(*)     AS orders,
       SUM(revenue) AS lifetime_revenue
FROM ranked
GROUP BY customer_id, first_date;
