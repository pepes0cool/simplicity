-- name: GetUserByMail :one
SELECT * FROM users
WHERE email = $1 LIMIT 1;

-- name: CreateUser :one
INSERT INTO users (
first_name,last_name, email, password_hash, gender, date_of_birth, height_cm, weight_kg, role, goals, active_type, location, created_at, updated_at)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, now(), now())
RETURNING *;

-- name: GetUserById :one
SELECT * FROM users
WHERE id = $1 LIMIT 1;

-- name: DeleteUser :exec
DELETE FROM users WHERE id = $1;

-- name: UpdateUser :one
UPDATE users SET first_name = $1,last_name = $2, gender = $3, date_of_birth = $4,
height_cm = $5, weight_kg = $6, goals = $7, location = COALESCE($8, location), updated_at = now(), profile_picture_url = COALESCE(NULLIF($9, ''), profile_picture_url) WHERE id = $10
RETURNING id, first_name, last_name, email, gender, date_of_birth, height_cm, weight_kg, goals, location, profile_picture_url;

-- name: UpdateUserRole :one
UPDATE users
SET role = $2, updated_at = now()
WHERE id = $1
RETURNING *;

-- name: UpdateUserPassword :exec
UPDATE users
SET password_hash = $2, updated_at = now()
WHERE id = $1;
