-- name: FindNearbyUsers :many
SELECT
    users.id,
    users.first_name,
    users.last_name,
    users.email,
    users.gender,
    users.date_of_birth,
    users.height_cm,
    users.weight_kg,
    users.role,
    users.email_verified,
    users.goals,
    users.active_type,
    users.location,
    users.created_at,
    users.updated_at,
    ST_Distance(users.location, ST_SetSRID(ST_MakePoint(sqlc.arg(longitude)::float, sqlc.arg(latitude)::float), 4326)::geography) as distance_meters,
    CASE
        WHEN conn.id IS NULL THEN 'NONE'
        WHEN conn.status = 'ACTIVE' THEN 'ACTIVE'
        WHEN conn.status = 'PENDING' AND conn.initiated_by = sqlc.arg(exclude_user_id)::int THEN 'PENDING_OUTGOING'
        WHEN conn.status = 'PENDING' THEN 'PENDING_INCOMING'
        ELSE 'NONE'
    END AS connection_status,
    COALESCE(conn.connection_type::text, '') AS connection_type
FROM users
LEFT JOIN LATERAL (
    SELECT c.id, c.status, c.initiated_by, c.connection_type, c.updated_at, c.created_at
    FROM user_connections c
    WHERE c.user_a_id = LEAST(users.id, sqlc.arg(exclude_user_id)::int)
      AND c.user_b_id = GREATEST(users.id, sqlc.arg(exclude_user_id)::int)
      AND c.status IN ('ACTIVE', 'PENDING')
    ORDER BY
      CASE WHEN c.status = 'ACTIVE' THEN 0 ELSE 1 END,
      c.updated_at DESC NULLS LAST,
      c.created_at DESC NULLS LAST
    LIMIT 1
) conn ON TRUE
WHERE
    users.location IS NOT NULL
  AND ST_DWithin(
        users.location,
        ST_SetSRID(ST_MakePoint(sqlc.arg(longitude)::float, sqlc.arg(latitude)::float), 4326)::geography,
        sqlc.arg(radius_meters)::float
      )
  AND (sqlc.narg(role)::user_role IS NULL OR users.role = sqlc.narg(role)::user_role)
  AND users.id != sqlc.arg(exclude_user_id)::int
ORDER BY distance_meters ASC
    LIMIT sqlc.arg(limit_count)::int
OFFSET sqlc.arg(offset_count)::int;
-- name: FindNearbyUsersByGoals :many
-- Find users with similar goals within a certain distance
SELECT
    id,
    first_name,
    last_name,
    email,
    gender,
    role,
    goals,
    location,
    ST_Distance(location, ST_SetSRID(ST_MakePoint(sqlc.arg(longitude)::float, sqlc.arg(latitude)::float), 4326)::geography) as distance_meters
FROM users
WHERE
    location IS NOT NULL
  AND goals && sqlc.arg(target_goals)::user_goal[]
    AND ST_DWithin(
        location,
        ST_SetSRID(ST_MakePoint(sqlc.arg(longitude)::float, sqlc.arg(latitude)::float), 4326)::geography,
        sqlc.arg(radius_meters)::float
    )
    AND id != sqlc.arg(exclude_user_id)::int
ORDER BY distance_meters ASC
    LIMIT sqlc.arg(limit_count)::int;
-- name: CountNearbyUsers :one
SELECT COUNT(*) as total
FROM users
WHERE
    location IS NOT NULL
  AND ST_DWithin(
        location,
        ST_SetSRID(ST_MakePoint(sqlc.arg(longitude)::float, sqlc.arg(latitude)::float), 4326)::geography,
        sqlc.arg(radius_meters)::float
      )
  AND (sqlc.narg(role)::user_role IS NULL OR role = sqlc.narg(role)::user_role)
  AND id != sqlc.arg(exclude_user_id)::int;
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
