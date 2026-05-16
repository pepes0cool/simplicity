-- name: ListForum :many
SELECT * FROM forums
ORDER BY id ASC
LIMIT $1 OFFSET $2;

-- name: CountForums :one
SELECT COUNT(*) FROM forums;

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
WITH paged_posts AS (
    SELECT
        p.id,
        p.forum_id,
        p.user_id,
        p.title,
        p.content,
        p.like_count,
        p.dislike_count,
        p.created_at,
        p.updated_at
    FROM forum_posts AS p
    WHERE p.forum_id = $1
    ORDER BY p.created_at DESC, p.id DESC
    LIMIT $3 OFFSET $4
)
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
    concat_ws(' ', u.first_name, u.last_name)::text AS author_name,
    u.is_official_account,
    COALESCE(NULLIF(trim(u.official_label), ''), '')::text AS official_label,
    COALESCE(NULLIF(trim(u.official_badge_style), ''), '')::text AS official_badge_style,
    COALESCE(comment_counts.comment_count, 0)::int AS comment_count,
    COALESCE(r.reaction::text, '') AS user_reaction,
    COALESCE(images.images, '[]') AS images
FROM paged_posts AS p
JOIN users AS u
    ON u.id = p.user_id
LEFT JOIN reactions AS r
    ON r.target_type = 'POST'
        AND r.target_id = p.id
        AND r.user_id = $2
LEFT JOIN LATERAL (
    SELECT COUNT(*)::int AS comment_count
    FROM forum_comments AS fc
    WHERE fc.post_id = p.id
) AS comment_counts ON TRUE
LEFT JOIN LATERAL (
    SELECT json_agg(json_build_object('id', i.id, 'image_url', i.image_url) ORDER BY i.id) AS images
    FROM post_comment_images AS i
    WHERE i.target_type = 'POST'
      AND i.target_id = p.id
) AS images ON TRUE
ORDER BY p.created_at DESC, p.id DESC;

-- name: CountPostsInForum :one
SELECT COUNT(*)
FROM forum_posts
WHERE forum_id = $1;


-- name: ListCommentByPost :many
    WITH paged_comments AS (
        SELECT c.id,
               c.post_id,
               c.user_id,
               c.content,
               c.like_count,
               c.dislike_count,
               c.created_at,
               c.updated_at
        FROM forum_comments AS c
        WHERE c.post_id = $1
        ORDER BY c.created_at ASC, c.id ASC
        LIMIT $3 OFFSET $4
    )
    SELECT c.id,
           c.post_id,
           c.user_id,
           c.content,
           c.like_count,
           c.dislike_count,
           c.created_at,
           c.updated_at,
           concat_ws(' ', u.first_name, u.last_name)::text AS author_name,
           u.is_official_account,
           COALESCE(NULLIF(trim(u.official_label), ''), '')::text AS official_label,
           COALESCE(NULLIF(trim(u.official_badge_style), ''), '')::text AS official_badge_style,
           COALESCE(r.reaction::text, '') AS user_reaction,
           COALESCE(images.images, '[]') AS images
    FROM paged_comments AS c
    JOIN users AS u
        ON u.id = c.user_id
    LEFT JOIN reactions AS r
        ON r.target_type = 'COMMENT'
            AND r.target_id = c.id
            AND r.user_id = $2
    LEFT JOIN LATERAL (
        SELECT json_agg(json_build_object('id', i.id, 'url', i.image_url) ORDER BY i.id) AS images
        FROM post_comment_images AS i
        WHERE i.target_type = 'COMMENT'
          AND i.target_id = c.id
    ) AS images ON TRUE
    ORDER BY c.created_at ASC, c.id ASC;

-- name: CountCommentsByPost :one
SELECT COUNT(*)
FROM forum_comments
WHERE post_id = $1;


-- name: CreatePost :one
INSERT INTO forum_posts (forum_id, user_id, title, content) VALUES ($1, $2, $3, $4) RETURNING *;

-- name: GetRecentDuplicatePost :one
SELECT *
FROM forum_posts
WHERE forum_id = sqlc.arg('forum_id')::int
  AND user_id = sqlc.arg('user_id')::int
  AND title = sqlc.arg('title')::varchar
  AND COALESCE(content, '') = sqlc.arg('content')::text
  AND created_at >= timezone('utc', now()) - make_interval(secs => sqlc.arg('within_seconds')::int)
ORDER BY id DESC
LIMIT 1;

-- name: CreateComment :one
INSERT INTO forum_comments (post_id, user_id, content)
VALUES ($1, $2, $3)
    RETURNING *;

-- name: GetRecentDuplicateComment :one
SELECT *
FROM forum_comments
WHERE post_id = sqlc.arg('post_id')::int
  AND user_id = sqlc.arg('user_id')::int
  AND content = sqlc.arg('content')::text
  AND created_at >= timezone('utc', now()) - make_interval(secs => sqlc.arg('within_seconds')::int)
ORDER BY id DESC
LIMIT 1;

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

-- name: GetCommentById :one
SELECT * FROM forum_comments WHERE id = $1;

-- name: UpsertPostReaction :one
WITH deleted AS (
    DELETE FROM reactions
    WHERE user_id = $1
      AND target_type = 'POST'
      AND target_id = $2
    RETURNING 1
)
INSERT INTO reactions (user_id, target_type, target_id, reaction)
SELECT
    $1,
    'POST',
    $2,
    sqlc.arg('reaction')::reaction_type
FROM (SELECT 1) AS seed
LEFT JOIN deleted ON TRUE
LIMIT 1
RETURNING *;

-- name: DeletePostReaction :exec
DELETE FROM reactions
WHERE user_id = $1
  AND target_type = 'POST'
  AND target_id = $2;

-- name: UpsertCommentReaction :one
WITH deleted AS (
    DELETE FROM reactions
    WHERE user_id = $1
      AND target_type = 'COMMENT'
      AND target_id = $2
    RETURNING 1
)
INSERT INTO reactions (user_id, target_type, target_id, reaction)
SELECT
    $1,
    'COMMENT',
    $2,
    sqlc.arg('reaction')::reaction_type
FROM (SELECT 1) AS seed
LEFT JOIN deleted ON TRUE
LIMIT 1
RETURNING *;

-- name: DeleteCommentReaction :exec
DELETE FROM reactions
WHERE user_id = $1
  AND target_type = 'COMMENT'
  AND target_id = $2;

-- name: GetPostReactionSummary :one
SELECT
    'POST'::text AS target_type,
    p.id AS target_id,
    COALESCE(r.reaction::text, '') AS user_reaction,
    p.like_count,
    p.dislike_count
FROM forum_posts AS p
LEFT JOIN reactions AS r
    ON r.target_type = 'POST'
        AND r.target_id = p.id
        AND r.user_id = $2
WHERE p.id = $1;

-- name: GetCommentReactionSummary :one
SELECT
    'COMMENT'::text AS target_type,
    c.id AS target_id,
    COALESCE(r.reaction::text, '') AS user_reaction,
    c.like_count,
    c.dislike_count
FROM forum_comments AS c
LEFT JOIN reactions AS r
    ON r.target_type = 'COMMENT'
        AND r.target_id = c.id
        AND r.user_id = $2
WHERE c.id = $1;
