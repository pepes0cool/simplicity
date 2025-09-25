-- name: GetUserByMail :one
SELECT * FROM users
WHERE email = $1 LIMIT 1;

-- name: CreateUser :one
INSERT INTO users (
first_name,last_name, email, password_hash, gender, date_of_birth, height_cm, weight_kg, role, goals, active_type, location)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
RETURNING *;