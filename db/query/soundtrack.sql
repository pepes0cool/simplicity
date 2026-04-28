-- name: InitializeSoundtrack :one
INSERT INTO soundtracks (
    uuid,
    status
) VALUES (
    $1, 'PENDING'
) RETURNING *;

-- name: FinalizeSoundtrack :one
UPDATE soundtracks
SET
    name = $2,
    url = $3,
    format = $4,
    duration = $5,
    status = 'ACTIVE'
WHERE uuid = $1 AND status = 'PENDING'
RETURNING *;

-- name: GetSoundtrack :one
SELECT * FROM soundtracks
WHERE id = $1 LIMIT 1;

-- name: GetSoundtrackByUuid :one
SELECT * FROM soundtracks
WHERE uuid = $1 LIMIT 1;

-- name: ListSoundtracks :many
SELECT * FROM soundtracks
WHERE status = 'ACTIVE'
ORDER BY name ASC
LIMIT $1
OFFSET $2;

-- name: CountSoundtracks :one
SELECT count(*) FROM soundtracks
WHERE status = 'ACTIVE';

-- name: UpdateSoundtrack :one
UPDATE soundtracks
SET
    name = COALESCE(sqlc.narg('name')::varchar, name),
    url = COALESCE(sqlc.narg('url')::varchar, url),
    format = COALESCE(sqlc.narg('format')::varchar, format),
    duration = COALESCE(sqlc.narg('duration')::integer, duration)
WHERE id = sqlc.arg('id')::int
RETURNING *;

-- name: DeleteSoundtrack :exec
DELETE FROM soundtracks
WHERE id = $1;

-- name: ListPendingSoundtracks :many
SELECT uuid FROM soundtracks
WHERE status = 'PENDING' AND created_at < NOW() - INTERVAL '15 minutes';

-- name: DeletePendingSoundtracks :exec
DELETE FROM soundtracks
WHERE status = 'PENDING' AND created_at < NOW() - INTERVAL '15 minutes';
