-- name: cohort_retention
-- Every observable (cohort, month_index) cell, including true zeros.
WITH cohorts AS (
    SELECT cohort_month, COUNT(*) AS cohort_size
    FROM dim_customer
    WHERE cohort_month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01'
    GROUP BY 1
),
grid AS (
    SELECT c.*, k.month_index
    FROM cohorts c
    CROSS JOIN range(0, 20) AS k(month_index)
    WHERE c.cohort_month + to_months(k.month_index::INT) <= DATE '2018-08-01'
),
activity AS (
    SELECT d.cohort_month,
           date_diff('month', d.cohort_month, f.order_month) AS month_index,
           COUNT(DISTINCT f.customer_id) AS active,
           SUM(f.revenue) AS revenue
    FROM fct_orders f
    JOIN dim_customer d USING (customer_id)
    GROUP BY 1, 2
),
joined AS (
    SELECT g.cohort_month, g.month_index, g.cohort_size,
           COALESCE(a.active, 0) AS active,
           COALESCE(a.revenue, 0) AS revenue
    FROM grid g
    LEFT JOIN activity a USING (cohort_month, month_index)
)
SELECT *,
       active / cohort_size AS customer_retention,
       revenue / FIRST_VALUE(revenue) OVER w AS revenue_retention,
       SUM(revenue) OVER w / FIRST_VALUE(revenue) OVER w AS cumulative_revenue_multiple
FROM joined
WINDOW w AS (PARTITION BY cohort_month ORDER BY month_index)
ORDER BY cohort_month, month_index;

-- name: quarterly_nrr
-- Marketplace analogue of NRR/GRR: how much of last quarter's buyers' spend recurs.
WITH q AS (
    SELECT customer_id, CAST(date_trunc('quarter', order_date) AS DATE) AS quarter, SUM(revenue) AS revenue
    FROM fct_orders
    WHERE order_date >= DATE '2017-01-01' AND order_date < DATE '2018-07-01'
    GROUP BY 1, 2
)
SELECT p.quarter AS base_quarter,
       COUNT(*) AS base_customers,
       COUNT(n.customer_id) AS retained_customers,
       SUM(p.revenue) AS base_revenue,
       SUM(COALESCE(n.revenue, 0)) / SUM(p.revenue) AS nrr,
       SUM(LEAST(p.revenue, COALESCE(n.revenue, 0))) / SUM(p.revenue) AS grr
FROM q p
LEFT JOIN q n ON n.customer_id = p.customer_id AND n.quarter = p.quarter + INTERVAL 3 MONTH
WHERE p.quarter < DATE '2018-04-01'
GROUP BY 1
ORDER BY 1;
