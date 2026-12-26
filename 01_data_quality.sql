-- name: data_quality
SELECT 'orders_total' AS check_name, COUNT(*)::DOUBLE AS value FROM raw_orders
UNION ALL SELECT 'orders_not_delivered', COUNT(*) FROM raw_orders WHERE order_status <> 'delivered'
UNION ALL SELECT 'delivered_without_items', COUNT(*) FROM raw_orders o ANTI JOIN items_by_order i USING (order_id) WHERE o.order_status = 'delivered'
UNION ALL SELECT 'orders_with_multiple_reviews', COUNT(*) FROM (SELECT order_id FROM raw_order_reviews GROUP BY 1 HAVING COUNT(*) > 1)
UNION ALL SELECT 'fct_orders_rows', COUNT(*) FROM fct_orders
UNION ALL SELECT 'fct_duplicate_order_ids', COUNT(*) - COUNT(DISTINCT order_id) FROM fct_orders
UNION ALL SELECT 'delivered_missing_delivery_date', COUNT(*) FROM fct_orders WHERE delivered_date IS NULL
UNION ALL SELECT 'delivered_missing_review', COUNT(*) FROM fct_orders WHERE review_score IS NULL
UNION ALL SELECT 'customers', COUNT(*) FROM dim_customer
UNION ALL SELECT 'customers_2plus_orders', COUNT(*) FROM dim_customer WHERE orders > 1
UNION ALL SELECT 'customers_repeat_on_later_day', COUNT(repeat_date) FROM dim_customer;
