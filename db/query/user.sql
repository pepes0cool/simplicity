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
