-- name: FindNearbyUsers :many
SELECT
    id,
    first_name,
    last_name,
    email,
    gender,
    date_of_birth,
    height_cm,
    weight_kg,
    role,
    email_verified,
    goals,
    active_type,
    location,
    created_at,
    updated_at,
    ST_Distance(location, ST_SetSRID(ST_MakePoint(sqlc.arg(longitude)::float, sqlc.arg(latitude)::float), 4326)::geography) as distance_meters
FROM users
WHERE
    location IS NOT NULL
  AND ST_DWithin(
        location,
        ST_SetSRID(ST_MakePoint(sqlc.arg(longitude)::float, sqlc.arg(latitude)::float), 4326)::geography,
        sqlc.arg(radius_meters)::float
      )
  AND (sqlc.narg(role)::user_role IS NULL OR role = sqlc.narg(role)::user_role)
  AND id != sqlc.arg(exclude_user_id)::int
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