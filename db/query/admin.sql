-- name: ListUsers :many
SELECT * FROM users
WHERE 
    (sqlc.narg('role')::user_role IS NULL OR role = sqlc.narg('role')) AND
    (sqlc.narg('gender')::text IS NULL OR gender = sqlc.narg('gender')) AND
    (sqlc.narg('min_weight')::float IS NULL OR weight_kg >= sqlc.narg('min_weight')) AND
    (sqlc.narg('max_weight')::float IS NULL OR weight_kg <= sqlc.narg('max_weight')) AND
    (sqlc.narg('min_height')::float IS NULL OR height_cm >= sqlc.narg('min_height')) AND
    (sqlc.narg('max_height')::float IS NULL OR height_cm <= sqlc.narg('max_height')) AND
    (sqlc.narg('goal')::user_goal IS NULL OR sqlc.narg('goal')::user_goal = ANY(goals))
ORDER BY created_at DESC
LIMIT sqlc.arg('limit_count')::int OFFSET sqlc.arg('offset_count')::int;

-- name: CountTotalUsers :one
SELECT COUNT(*) FROM users
WHERE 
    (sqlc.narg('role')::user_role IS NULL OR role = sqlc.narg('role')) AND
    (sqlc.narg('gender')::text IS NULL OR gender = sqlc.narg('gender')) AND
    (sqlc.narg('min_weight')::float IS NULL OR weight_kg >= sqlc.narg('min_weight')) AND
    (sqlc.narg('max_weight')::float IS NULL OR weight_kg <= sqlc.narg('max_weight')) AND
    (sqlc.narg('min_height')::float IS NULL OR height_cm >= sqlc.narg('min_height')) AND
    (sqlc.narg('max_height')::float IS NULL OR height_cm <= sqlc.narg('max_height')) AND
    (sqlc.narg('goal')::user_goal IS NULL OR sqlc.narg('goal')::user_goal = ANY(goals));

-- name: ListActiveUsers :many
SELECT DISTINCT u.* 
FROM users u
LEFT JOIN workout_sessions ws ON ws.user_id = u.id AND ws.start_time >= NOW() - INTERVAL '30 days'
WHERE u.updated_at >= NOW() - INTERVAL '30 days' OR ws.id IS NOT NULL
ORDER BY u.created_at DESC
LIMIT sqlc.arg('limit_count')::int OFFSET sqlc.arg('offset_count')::int;

-- name: CountActiveUsers :one
SELECT COUNT(DISTINCT u.id)
FROM users u
LEFT JOIN workout_sessions ws ON ws.user_id = u.id AND ws.start_time >= NOW() - INTERVAL '30 days'
WHERE u.updated_at >= NOW() - INTERVAL '30 days' OR ws.id IS NOT NULL;

-- name: CountNewUsersLastDays :one
SELECT COUNT(*) FROM users
WHERE created_at >= NOW() - CAST(sqlc.arg('days')::text || ' days' AS INTERVAL);

-- name: GetDAU :one
SELECT COUNT(DISTINCT user_id) FROM (
    SELECT user_id FROM user_nutrition_logs WHERE created_at >= NOW() - INTERVAL '24 hours'
    UNION
    SELECT user_id FROM workout_sessions WHERE start_time >= NOW() - INTERVAL '24 hours'
    UNION
    SELECT id AS user_id FROM users WHERE updated_at >= NOW() - INTERVAL '24 hours'
) as active_users;

-- name: GetMAU :one
SELECT COUNT(DISTINCT user_id) FROM (
    SELECT user_id FROM user_nutrition_logs WHERE created_at >= NOW() - INTERVAL '30 days'
    UNION
    SELECT user_id FROM workout_sessions WHERE start_time >= NOW() - INTERVAL '30 days'
    UNION
    SELECT id AS user_id FROM users WHERE updated_at >= NOW() - INTERVAL '30 days'
) as active_users;

-- name: GetRetentionRate :one
WITH cohort AS (
    SELECT id FROM users 
    WHERE created_at >= NOW() - CAST(sqlc.arg('days')::text || ' days' AS INTERVAL) - INTERVAL '24 hours'
      AND created_at < NOW() - CAST(sqlc.arg('days')::text || ' days' AS INTERVAL)
),
active_in_period AS (
    SELECT DISTINCT user_id 
    FROM (
        SELECT user_id FROM user_nutrition_logs WHERE created_at >= NOW() - INTERVAL '24 hours'
        UNION
        SELECT user_id FROM workout_sessions WHERE start_time >= NOW() - INTERVAL '24 hours'
    ) as activity
)
SELECT 
    CASE WHEN COUNT(c.id) = 0 THEN 0.0
    ELSE (COUNT(a.user_id)::float / COUNT(c.id)::float) * 100 END as retention_rate
FROM cohort c
LEFT JOIN active_in_period a ON c.id = a.user_id;

-- name: GetChurnRate :one
SELECT 
    CASE WHEN COUNT(*) = 0 THEN 0.0
    ELSE (COUNT(*) FILTER (WHERE updated_at < NOW() - INTERVAL '30 days')::float / COUNT(*)::float) * 100 END as churn_rate
FROM users;

-- segment count queries
-- name: GetGenderSegmentation :many
SELECT gender, COUNT(*) as count FROM users GROUP BY gender;

-- name: GetAgeSegmentation :many
SELECT 
    CASE 
        WHEN age < 18 THEN 'Under 18'
        WHEN age BETWEEN 18 AND 24 THEN '18-24'
        WHEN age BETWEEN 25 AND 34 THEN '25-34'
        WHEN age BETWEEN 35 AND 44 THEN '35-44'
        WHEN age BETWEEN 45 AND 54 THEN '45-54'
        ELSE '55+'
    END as age_range,
    COUNT(*) as count
FROM (
    SELECT EXTRACT(YEAR FROM age(date_of_birth)) as age FROM users
) as ages
GROUP BY age_range;

-- name: GetLocationSegmentation :many
SELECT 
    CASE 
        WHEN location IS NOT NULL AND ST_Within(location::geometry, ST_MakeEnvelope(102.170435826, 8.59975962975, 109.33526981, 23.3520633001, 4326))
        THEN 'Vietnam'
        ELSE 'Other'
    END as region,
    COUNT(*) as count
FROM users
GROUP BY region;

-- name: GetGoalSegmentation :many
SELECT goal, COUNT(*) as count 
FROM (
    SELECT unnest(goals)::user_goal as goal FROM users
) as goals
GROUP BY goal;

-- name: GetMonthlyRevenue :one
SELECT COALESCE(SUM(amount), 0.0)::float AS monthly_revenue
FROM payments
WHERE status = 'COMPLETED' AND payment_date >= NOW() - INTERVAL '30 days';

-- name: GetYearlyRevenue :one
SELECT COALESCE(SUM(amount), 0.0)::float AS yearly_revenue
FROM payments
WHERE status = 'COMPLETED' AND payment_date >= NOW() - INTERVAL '1 year';

-- name: GetActivePlanSubscribers :many
SELECT p.name AS plan_name, COUNT(s.id) AS active_subscribers
FROM subscriptions s
JOIN plans p ON s.plan_id = p.id
WHERE s.status = 'ACTIVE'
GROUP BY p.name;

-- name: ListVoucherRedemptionsAdmin :many
SELECT 
    vr.id AS redemption_id,
    vc.code AS voucher_code,
    u.email AS user_email,
    COALESCE(p.name, 'No Plan') AS plan_name,
    vr.redeemed_at,
    vr.status
FROM voucher_redemptions vr
JOIN voucher_codes vc ON vr.voucher_id = vc.id
JOIN users u ON vr.user_id = u.id
LEFT JOIN payments pay ON vr.payment_id = pay.id
LEFT JOIN subscriptions s ON pay.subscription_id = s.id
LEFT JOIN plans p ON s.plan_id = p.id
ORDER BY vr.redeemed_at DESC
LIMIT sqlc.arg('limit_count')::int OFFSET sqlc.arg('offset_count')::int;

-- name: AdminListPlanSubscribers :many
SELECT
    s.id AS subscription_id,
    u.id AS user_id,
    u.first_name,
    u.last_name,
    u.email,
    s.start_date,
    s.end_date,
    s.status
FROM subscriptions s
JOIN users u ON s.user_id = u.id
WHERE s.plan_id = sqlc.arg('plan_id')::int AND s.status = 'ACTIVE'
ORDER BY s.start_date DESC
LIMIT sqlc.arg('limit_count')::int OFFSET sqlc.arg('offset_count')::int;

-- name: AdminCountPlanSubscribers :one
SELECT COUNT(*)
FROM subscriptions
WHERE plan_id = sqlc.arg('plan_id')::int AND status = 'ACTIVE';
