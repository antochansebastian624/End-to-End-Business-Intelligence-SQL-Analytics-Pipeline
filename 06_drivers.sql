-- name: repeat_drivers
-- Landmark design: the clock starts once the first order has been delivered AND reviewed,
-- so the experience is known before the outcome. Earlier repeaters are excluded.
WITH first_order AS (
    SELECT * FROM fct_orders
    QUALIFY ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY purchased_at, order_id) = 1
),
e AS (
    SELECT f.*, d.repeat_date,
           GREATEST(f.delivered_date, COALESCE(f.review_date, f.delivered_date)) AS landmark
    FROM first_order f JOIN dim_customer d USING (customer_id)
    WHERE f.delivered_date IS NOT NULL
),
x AS (
    SELECT *, COALESCE(date_diff('day', landmark, repeat_date) <= 180, FALSE)::INT AS repeated
    FROM e
    WHERE landmark + 180 <= DATE '2018-08-31'
      AND (repeat_date IS NULL OR repeat_date > landmark)
),
long AS (
    SELECT 'overall' AS driver, 'all' AS segment, repeated FROM x
    UNION ALL SELECT 'delivery', CASE WHEN delivered_date > promised_date THEN 'late' ELSE 'on time' END, repeated FROM x
    UNION ALL SELECT 'review', CASE WHEN review_score IS NULL THEN 'none' WHEN review_score <= 2 THEN '1-2 stars'
                                    WHEN review_score = 3 THEN '3 stars' ELSE '4-5 stars' END, repeated FROM x
    UNION ALL SELECT 'payment', COALESCE(payment_type, 'unknown'), repeated FROM x
    UNION ALL SELECT 'category', category, repeated FROM x
)
SELECT driver, segment, COUNT(*) AS customers, SUM(repeated) AS repeaters, AVG(repeated) AS repeat_rate
FROM long
GROUP BY 1, 2
HAVING COUNT(*) >= 1000 OR driver IN ('delivery', 'review')
ORDER BY driver, repeat_rate DESC;
