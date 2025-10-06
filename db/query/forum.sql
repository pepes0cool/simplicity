-- name: ListForum :many
SELECT * FROM forums
LIMIT $1 OFFSET $2;

-- name: CreateForum :one
INSERT INTO forums (name, description) VALUES ($1, $2) RETURNING *;

-- name: DeleteForum :exec
DELETE FROM forums WHERE id = $1;

-- name: UpdateForum :one
UPDATE forums SET name = $1, description = $2 WHERE id = $3 RETURNING *;

-- name: ListPostInForum :many
SELECT id, user_id, title, content, created_at, updated_at FROM forum_posts
WHERE forum_id = $1 LIMIT $2 OFFSET $3;

-- name: CreatePost :one
INSERT INTO forum_posts (forum_id, user_id, title, content) VALUES ($1, $2, $3, $4) RETURNING *;

