-- name: GetUser :one
SELECT * FROM users
WHERE username = $1 LIMIT 1;

-- name: CreateUser :one
INSERT INTO users (
full_name, email, username, password_hash
) VALUES ($1, $2, $3, $4) RETURNING *;