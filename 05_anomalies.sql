-- name: daily_anomalies
-- Robust z-score of daily orders against the previous 8 same weekdays (no look-ahead).
WITH days AS (
    SELECT CAST(d AS DATE) AS day
    FROM range(DATE '2017-01-01', DATE '2018-08-24', INTERVAL 1 DAY) t(d)
),
daily AS (
    SELECT day, COUNT(f.order_id) AS orders, COALESCE(SUM(f.revenue), 0) AS revenue
    FROM days LEFT JOIN fct_orders f ON f.order_date = day
    GROUP BY 1
),
hist AS (
    SELECT day, orders, revenue,
           list(orders) OVER (PARTITION BY dayofweek(day) ORDER BY day
                              ROWS BETWEEN 8 PRECEDING AND 1 PRECEDING) AS prior
    FROM daily
),
med AS (
    SELECT *, list_median(prior) AS baseline FROM hist WHERE len(prior) = 8
),
scored AS (
    SELECT day, orders, revenue, baseline,
           list_median(list_transform(prior, lambda x: abs(x - baseline))) AS mad
    FROM med
)
SELECT day, orders, baseline, revenue,
       (orders - baseline) / GREATEST(1.4826 * mad, sqrt(GREATEST(baseline, 1))) AS robust_z
FROM scored
ORDER BY day;

-- name: delivery_by_state_episode
-- Which states drove the Feb-Mar 2018 late-delivery spike? Baseline = Jun 2017-Jan 2018.
WITH x AS (
    SELECT state,
           CASE WHEN order_month IN (DATE '2018-02-01', DATE '2018-03-01') THEN 'spike'
                WHEN order_month BETWEEN DATE '2017-06-01' AND DATE '2018-01-01' THEN 'base' END AS period,
           (delivered_date > promised_date)::INT AS late, handling_days, transit_days
    FROM fct_orders
    WHERE delivered_date IS NOT NULL
),
s AS (
    SELECT state,
           COUNT(*) FILTER (WHERE period = 'spike') AS spike_orders,
           AVG(late) FILTER (WHERE period = 'base') AS base_late_rate,
           AVG(late) FILTER (WHERE period = 'spike') AS spike_late_rate,
           AVG(transit_days) FILTER (WHERE period = 'spike') - AVG(transit_days) FILTER (WHERE period = 'base') AS transit_change,
           AVG(handling_days) FILTER (WHERE period = 'spike') - AVG(handling_days) FILTER (WHERE period = 'base') AS handling_change
    FROM x WHERE period IS NOT NULL GROUP BY 1
)
SELECT *,
       spike_orders * (spike_late_rate - base_late_rate) AS excess_late_orders,
       RANK() OVER (ORDER BY spike_orders * (spike_late_rate - base_late_rate) DESC) AS impact_rank
FROM s
ORDER BY impact_rank;
