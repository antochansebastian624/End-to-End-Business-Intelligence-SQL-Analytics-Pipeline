-- name: cohort_churn
-- Churned (N days) = no purchase on a later day within N days of the first one.
-- A customer counts only if the full N days are observable (no right-censoring bias).
WITH params AS (SELECT DATE '2018-08-31' AS as_of),
base AS (
    SELECT d.cohort_month, h.horizon,
           COALESCE(date_diff('day', d.first_date, d.repeat_date) <= h.horizon, FALSE) AS repeated
    FROM dim_customer d
    CROSS JOIN (VALUES (90), (180)) AS h(horizon)
    CROSS JOIN params p
    WHERE d.first_date + h.horizon <= p.as_of
      AND d.cohort_month >= DATE '2017-01-01'
)
SELECT cohort_month, horizon,
       COUNT(*) AS eligible_customers,
       SUM(repeated::INT) AS repeaters,
       1 - AVG(repeated::INT) AS churn_rate
FROM base
GROUP BY 1, 2
ORDER BY 2, 1;
