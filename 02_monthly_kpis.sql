-- name: monthly_kpis
-- Window: Jan-2017 to Aug-2018 (months outside it are sparse or truncated).
WITH m AS (
    SELECT f.order_month,
           COUNT(*) AS orders,
           COUNT(DISTINCT f.customer_id) AS customers,
           SUM(f.revenue) AS revenue,
           SUM(f.revenue) FILTER (WHERE f.order_month = d.cohort_month) AS new_revenue,
           SUM(f.revenue) FILTER (WHERE f.order_month > d.cohort_month) AS returning_revenue,
           AVG(f.review_score) AS avg_review,
           AVG((f.delivered_date > f.promised_date)::INT) AS late_rate,
           AVG(f.handling_days) AS handling_days,
           AVG(f.transit_days) AS transit_days
    FROM fct_orders f
    JOIN dim_customer d USING (customer_id)
    WHERE f.order_month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01'
    GROUP BY 1
)
SELECT *,
       revenue / orders AS aov,
       returning_revenue / revenue AS returning_revenue_share,
       revenue / LAG(revenue) OVER (ORDER BY order_month) - 1 AS revenue_mom
FROM m
ORDER BY order_month;
