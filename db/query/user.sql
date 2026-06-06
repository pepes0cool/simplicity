-- name: FindNearbyUsers :many
WITH search_origin AS (
    SELECT ST_SetSRID(ST_MakePoint(sqlc.arg(longitude)::float, sqlc.arg(latitude)::float), 4326)::geography AS location
),
nearby AS (
    SELECT
        users.id,
        users.first_name,
        users.last_name,
        users.profile_picture_url,
        users.email,
        users.gender,
        users.role,
        users.goals,
        ST_Distance(users.location, search_origin.location) as distance_meters
    FROM users
    CROSS JOIN search_origin
    LEFT JOIN user_settings us ON us.user_id = users.id
    WHERE
        users.location IS NOT NULL
      AND COALESCE(us.nearby_discoverable, true) = true
      AND ST_DWithin(
            users.location,
            search_origin.location,
            sqlc.arg(radius_meters)::float
          )
      AND (sqlc.narg(role)::user_role IS NULL OR users.role = sqlc.narg(role)::user_role)
      AND users.id != sqlc.arg(exclude_user_id)::int
    ORDER BY distance_meters ASC
        LIMIT sqlc.arg(limit_count)::int
    OFFSET sqlc.arg(offset_count)::int
)
SELECT
    nearby.id,
    nearby.first_name,
    nearby.last_name,
    nearby.profile_picture_url,
    nearby.email,
    nearby.gender,
    nearby.role,
    nearby.goals,
    nearby.distance_meters,
    CASE
        WHEN conn.id IS NULL THEN 'NONE'
        WHEN conn.status = 'ACTIVE' THEN 'ACTIVE'
        WHEN conn.status = 'PENDING' AND conn.initiated_by = sqlc.arg(exclude_user_id)::int THEN 'PENDING_OUTGOING'
        WHEN conn.status = 'PENDING' THEN 'PENDING_INCOMING'
        ELSE 'NONE'
    END AS connection_status,
    COALESCE(conn.connection_type::text, '') AS connection_type,
    CASE
        WHEN conn.id IS NULL THEN true
        WHEN conn.status = 'REJECTED'
            THEN COALESCE(conn.updated_at, conn.created_at) + make_interval(secs => sqlc.arg(rejected_resend_cooldown_seconds)::int) <= NOW()
        ELSE false
    END AS can_send_connection_request,
    CASE
        WHEN conn.status = 'REJECTED'
            THEN COALESCE(conn.updated_at, conn.created_at)
        ELSE NULL
    END AS last_rejected_at
FROM nearby
LEFT JOIN LATERAL (
    SELECT c.id, c.status, c.initiated_by, c.connection_type, c.updated_at, c.created_at
    FROM user_connections c
    WHERE c.user_a_id = LEAST(nearby.id, sqlc.arg(exclude_user_id)::int)
      AND c.user_b_id = GREATEST(nearby.id, sqlc.arg(exclude_user_id)::int)
    ORDER BY
      CASE
          WHEN c.status = 'ACTIVE' THEN 0
          WHEN c.status = 'PENDING' THEN 1
          WHEN c.status = 'BLOCKED' THEN 2
          WHEN c.status = 'REJECTED' THEN 3
          ELSE 4
      END,
      c.updated_at DESC NULLS LAST,
      c.created_at DESC NULLS LAST
    LIMIT 1
) conn ON TRUE
ORDER BY nearby.distance_meters ASC;
-- name: FindNearbyUsersByGoals :many
-- Find users with similar goals within a certain distance
SELECT
    users.id,
    users.first_name,
    users.last_name,
    users.profile_picture_url,
    users.email,
    users.gender,
    users.role,
    users.goals,
    users.location,
    ST_Distance(users.location, ST_SetSRID(ST_MakePoint(sqlc.arg(longitude)::float, sqlc.arg(latitude)::float), 4326)::geography) as distance_meters
FROM users
LEFT JOIN user_settings us ON us.user_id = users.id
WHERE
    users.location IS NOT NULL
  AND COALESCE(us.nearby_discoverable, true) = true
  AND users.goals && sqlc.arg(target_goals)::user_goal[]
    AND ST_DWithin(
        users.location,
        ST_SetSRID(ST_MakePoint(sqlc.arg(longitude)::float, sqlc.arg(latitude)::float), 4326)::geography,
        sqlc.arg(radius_meters)::float
    )
    AND users.id != sqlc.arg(exclude_user_id)::int
ORDER BY distance_meters ASC
    LIMIT sqlc.arg(limit_count)::int;
-- name: CountNearbyUsers :one
WITH search_origin AS (
    SELECT ST_SetSRID(ST_MakePoint(sqlc.arg(longitude)::float, sqlc.arg(latitude)::float), 4326)::geography AS location
)
SELECT COUNT(*) as total
FROM users
       CROSS JOIN search_origin
       LEFT JOIN user_settings us ON us.user_id = users.id
WHERE
    users.location IS NOT NULL
  AND COALESCE(us.nearby_discoverable, true) = true
  AND ST_DWithin(
        users.location,
        search_origin.location,
        sqlc.arg(radius_meters)::float
      )
  AND (sqlc.narg(role)::user_role IS NULL OR users.role = sqlc.narg(role)::user_role)
  AND users.id != sqlc.arg(exclude_user_id)::int;
-- name: GetUserDistance :one
-- Get distance between two users
SELECT
    ST_Distance(
            (SELECT location FROM users WHERE id = sqlc.arg(user_id_1)::int),
        (SELECT location FROM users WHERE id = sqlc.arg(user_id_2)::int)
    ) as distance_meters;

-- name: GetUserLocation :one
-- Get user's latitude and longitude from their location
SELECT
    ST_Y(location::geometry) as latitude,
    ST_X(location::geometry) as longitude
FROM users
WHERE id = sqlc.arg(user_id)::int
AND location IS NOT NULL;

-- name: GetPublicUserProfile :one
SELECT
    u.id,
    u.first_name,
    u.last_name,
    u.profile_picture_url,
    u.role,
    u.goals,
    COALESCE(us.public_profile, true)::bool AS public_profile,
    COALESCE(us.show_workout_stats, true)::bool AS show_workout_stats,
    COALESCE(us.show_nutrition_stats, true)::bool AS show_nutrition_stats,
    CASE
        WHEN u.id = sqlc.arg(viewer_id)::int THEN 'SELF'
        WHEN conn.id IS NULL THEN 'NONE'
        WHEN conn.status = 'ACTIVE' THEN 'ACTIVE'
        WHEN conn.status = 'PENDING' AND conn.initiated_by = sqlc.arg(viewer_id)::int THEN 'PENDING_OUTGOING'
        WHEN conn.status = 'PENDING' THEN 'PENDING_INCOMING'
        ELSE 'NONE'
    END AS connection_status,
    COALESCE(conn.connection_type::text, '') AS connection_type,
    COALESCE(forum_stats.post_count, 0)::int AS forum_post_count,
    COALESCE(forum_stats.comment_count, 0)::int AS forum_comment_count,
    forum_stats.latest_post_title,
    forum_stats.latest_post_at,
    COALESCE(workout_stats.total_sessions, 0)::int AS workout_total_sessions,
    COALESCE(workout_stats.last_workout_at, '1970-01-01'::timestamp) AS last_workout_at,
    COALESCE(workout_stats.total_calories_burned, 0)::float AS workout_total_calories_burned,
    COALESCE(meal_stats.latest_meal_plan_title, '')::text AS latest_meal_plan_title,
    meal_stats.latest_meal_plan_at,
    COALESCE(nutrition_stats.logged_days, 0)::int AS nutrition_logged_days,
    COALESCE(nutrition_stats.avg_calories, 0)::float AS nutrition_avg_calories
FROM users u
LEFT JOIN user_settings us ON us.user_id = u.id
LEFT JOIN LATERAL (
    SELECT c.id, c.status, c.initiated_by, c.connection_type
    FROM user_connections c
    WHERE c.user_a_id = LEAST(u.id, sqlc.arg(viewer_id)::int)
      AND c.user_b_id = GREATEST(u.id, sqlc.arg(viewer_id)::int)
    ORDER BY
      CASE
          WHEN c.status = 'ACTIVE' THEN 0
          WHEN c.status = 'PENDING' THEN 1
          WHEN c.status = 'BLOCKED' THEN 2
          WHEN c.status = 'REJECTED' THEN 3
          ELSE 4
      END,
      c.updated_at DESC NULLS LAST,
      c.created_at DESC NULLS LAST
    LIMIT 1
) conn ON TRUE
LEFT JOIN LATERAL (
    SELECT
        (
            SELECT COUNT(*)::int
            FROM forum_posts p
            WHERE p.user_id = u.id
        ) AS post_count,
        (
            SELECT COUNT(*)::int
            FROM forum_comments c
            WHERE c.user_id = u.id
        ) AS comment_count,
        COALESCE((
            SELECT p2.title
            FROM forum_posts p2
            WHERE p2.user_id = u.id
            ORDER BY p2.created_at DESC, p2.id DESC
            LIMIT 1
        ), '')::text AS latest_post_title,
        (
            SELECT p2.created_at
            FROM forum_posts p2
            WHERE p2.user_id = u.id
            ORDER BY p2.created_at DESC, p2.id DESC
            LIMIT 1
        ) AS latest_post_at
) forum_stats ON TRUE
LEFT JOIN LATERAL (
    SELECT
        COUNT(*)::int AS total_sessions,
        MAX(start_time) AS last_workout_at,
        COALESCE(SUM(total_calories_burned), 0)::float AS total_calories_burned
    FROM workout_sessions ws
    WHERE ws.user_id = u.id
) workout_stats ON TRUE
LEFT JOIN LATERAL (
    SELECT
        mp.title AS latest_meal_plan_title,
        mp.created_at AS latest_meal_plan_at
    FROM meal_plans mp
    WHERE mp.creator_id = u.id
    ORDER BY mp.created_at DESC, mp.id DESC
    LIMIT 1
) meal_stats ON TRUE
LEFT JOIN LATERAL (
    SELECT
        COUNT(*)::int AS logged_days,
        COALESCE(AVG(dns.total_calories_in), 0)::float AS avg_calories
    FROM daily_nutrition_summaries dns
    WHERE dns.user_id = u.id
      AND dns.log_date >= CURRENT_DATE - INTERVAL '30 days'
) nutrition_stats ON TRUE
WHERE u.id = sqlc.arg(profile_user_id)::int;
