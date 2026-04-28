-- name: InitializeBoss :one
INSERT INTO bosses (
    uuid,
    status
) VALUES (
    $1, 'PENDING'
) RETURNING *;

-- name: FinalizeBoss :one
UPDATE bosses
SET
    name = $2,
    description = $3,
    idle_url = $4,
    attack_url = $5,
    hurt_url = $6,
    death_url = $7,
    base_hp = $8,
    base_dmg = $9,
    attack_speed = $10,
    status = 'ACTIVE',
    updated_at = NOW()
WHERE uuid = $1 AND status = 'PENDING'
RETURNING *;

-- name: GetBoss :one
SELECT * FROM bosses
WHERE id = $1 LIMIT 1;

-- name: ListBosses :many
SELECT * FROM bosses
WHERE status = 'ACTIVE'
ORDER BY name ASC
LIMIT $1
OFFSET $2;

-- name: CountBosses :one
SELECT count(*) FROM bosses
WHERE status = 'ACTIVE';

-- name: UpdateBoss :one
UPDATE bosses
SET
    name = COALESCE(sqlc.narg('name')::varchar, name),
    description = COALESCE(sqlc.narg('description')::text, description),
    idle_url = COALESCE(sqlc.narg('idle_url')::varchar, idle_url),
    attack_url = COALESCE(sqlc.narg('attack_url')::varchar, attack_url),
    hurt_url = COALESCE(sqlc.narg('hurt_url')::varchar, hurt_url),
    death_url = COALESCE(sqlc.narg('death_url')::varchar, death_url),
    base_hp = COALESCE(sqlc.narg('base_hp')::integer, base_hp),
    base_dmg = COALESCE(sqlc.narg('base_dmg')::integer, base_dmg),
    attack_speed = COALESCE(sqlc.narg('attack_speed')::integer, attack_speed),
    updated_at = NOW()
WHERE id = sqlc.arg('id')::int
RETURNING *;

-- name: DeleteBoss :exec
DELETE FROM bosses
WHERE id = $1;

-- name: ListPendingBosses :many
SELECT uuid FROM bosses
WHERE status = 'PENDING' AND created_at < NOW() - INTERVAL '15 minutes';

-- name: DeletePendingBosses :exec
DELETE FROM bosses
WHERE status = 'PENDING' AND created_at < NOW() - INTERVAL '15 minutes';
