-- name: ListForum :many
SELECT * FROM forums
LIMIT $1 OFFSET $2;

-- name: CreateForum :one
INSERT INTO forums (name, description) VALUES ($1, $2) RETURNING *;

-- name: DeleteForum :exec
DELETE FROM forums WHERE id = $1;

-- name: UpdateForum :one
UPDATE forums
SET name = $1, description = $2, updated_at = NOW()
WHERE id = $3
    RETURNING *;

-- name: ListPostInForum :many
SELECT
    p.id,
    p.forum_id,
    p.user_id,
    p.title,
    p.content,
    p.like_count,
    p.dislike_count,
    p.created_at,
    p.updated_at,
    COALESCE(
            json_agg(json_build_object('id', i.id, 'image_url', i.image_url))
            FILTER (WHERE i.id IS NOT NULL),
            '[]'
    ) AS images
FROM forum_posts AS p
         LEFT JOIN post_comment_images AS i
            ON i.target_type = 'POST' AND i.target_id = p.id
WHERE p.forum_id = $1
GROUP BY p.id
ORDER BY p.created_at DESC
    LIMIT $2 OFFSET $3;


-- name: ListCommentByPost :many
    SELECT c.id,
           c.user_id,
           c.content,
           c.like_count,
           c.dislike_count,
           c.created_at,
           c.updated_at,
           COALESCE(
                json_agg(json_build_object('id', i.id, 'url',i.image_url))
                FILTER(WHERE i.id IS NOT NULL),
                '[]'
           ) AS images
    FROM forum_comments as c
    LEFT JOIN post_comment_images AS i
        ON i.target_type = 'COMMENT' AND i.target_id = c.id
    WHERE c.post_id = $1
    GROUP BY c.id
    ORDER BY c.created_at ASC
    LIMIT $2 OFFSET $3;


-- name: CreatePost :one
INSERT INTO forum_posts (forum_id, user_id, title, content) VALUES ($1, $2, $3, $4) RETURNING *;

-- name: CreateComment :one
INSERT INTO forum_comments (post_id, user_id, content)
VALUES ($1, $2, $3)
    RETURNING *;

-- name: AddImage :one
INSERT INTO post_comment_images (target_type, target_id, image_url)
VALUES ($1, $2, $3)
    RETURNING *;

-- name: ListImagesByTarget :many
SELECT id, image_url, created_at
FROM post_comment_images
WHERE target_type = $1 AND target_id = $2
ORDER BY created_at ASC;

-- name: GetForumById :one
SELECT * FROM forums WHERE id = $1;

-- name: GetPostById :one
SELECT * FROM forum_posts WHERE id = $1;