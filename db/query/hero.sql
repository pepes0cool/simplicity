-- name: InitializeHero :one
INSERT INTO heroes (
    uuid,
    status
) VALUES (
    $1, 'PENDING'
) RETURNING *;

-- name: FinalizeHero :one
UPDATE heroes
SET
    name = $2,
    base_hp = $3,
    base_dmg = $4,
    hp_growth = $5,
    dmg_growth = $6,
    idle_url = $7,
    attack_url = $8,
    hurt_url = $9,
    death_url = $10,
    unlock_coins = $11,
    is_exclusive = $12,
    status = 'ACTIVE'
WHERE uuid = $1 AND status = 'PENDING'
RETURNING *;

-- name: CreateHero :one
INSERT INTO heroes (
    uuid, name, base_hp, base_dmg, hp_growth, dmg_growth, unlock_coins, is_exclusive, status
) VALUES (
    $1, $2, $3, $4, $5, $6, $7, $8, 'ACTIVE'
) RETURNING *;

-- name: GetHero :one
SELECT * FROM heroes WHERE id = $1 LIMIT 1;

-- name: ListHeroes :many
SELECT * FROM heroes
WHERE status = 'ACTIVE'
ORDER BY id
LIMIT $1 OFFSET $2;

-- name: CountHeroes :one
SELECT count(*) FROM heroes
WHERE status = 'ACTIVE';

-- name: UpdateHero :one
UPDATE heroes
SET
    name = COALESCE(sqlc.narg('name')::varchar, name),
    base_hp = COALESCE(sqlc.narg('base_hp')::int, base_hp),
    base_dmg = COALESCE(sqlc.narg('base_dmg')::int, base_dmg),
    hp_growth = COALESCE(sqlc.narg('hp_growth')::int, hp_growth),
    dmg_growth = COALESCE(sqlc.narg('dmg_growth')::int, dmg_growth),
    idle_url = COALESCE(sqlc.narg('idle_url')::varchar, idle_url),
    attack_url = COALESCE(sqlc.narg('attack_url')::varchar, attack_url),
    hurt_url = COALESCE(sqlc.narg('hurt_url')::varchar, hurt_url),
    death_url = COALESCE(sqlc.narg('death_url')::varchar, death_url),
    unlock_coins = COALESCE(sqlc.narg('unlock_coins')::int, unlock_coins),
    is_exclusive = COALESCE(sqlc.narg('is_exclusive')::boolean, is_exclusive)
WHERE id = sqlc.arg('id')::int
RETURNING *;

-- name: DeleteHero :exec
DELETE FROM heroes WHERE id = $1;

-- name: CreateHeroSkill :one
INSERT INTO hero_skills (
    hero_id, name, description, effect_payload, duration, cooldown, unlock_coins
) VALUES (
    $1, $2, $3, $4, $5, $6, $7
) RETURNING *;

-- name: ListHeroSkills :many
SELECT * FROM hero_skills WHERE hero_id = $1 ORDER BY id;

-- name: DeleteHeroSkill :exec
DELETE FROM hero_skills WHERE id = $1;

-- name: ListPendingHeroes :many
SELECT uuid FROM heroes
WHERE status = 'PENDING' AND created_at < NOW() - INTERVAL '15 minutes';

-- name: DeletePendingHeroes :exec
DELETE FROM heroes
WHERE status = 'PENDING' AND created_at < NOW() - INTERVAL '15 minutes';

-- name: GetUserHero :one
SELECT * FROM user_heroes WHERE user_id = $1 AND hero_id = $2 LIMIT 1;

-- name: ListUserHeroes :many
SELECT 
    uh.*, 
    h.name as hero_name, 
    (h.base_hp + (uh.level - 1) * h.hp_growth)::int as current_hp,
    (h.base_dmg + (uh.level - 1) * h.dmg_growth)::int as current_dmg,
    h.base_hp, h.base_dmg, h.hp_growth, h.dmg_growth,
    h.idle_url, h.attack_url, h.hurt_url, h.death_url,
    h.unlock_coins
FROM user_heroes uh
JOIN heroes h ON h.id = uh.hero_id
WHERE uh.user_id = $1
ORDER BY uh.id;

-- name: CreateUserHero :one
INSERT INTO user_heroes (
    user_id, hero_id, level, is_unlocked
) VALUES (
    $1, $2, $3, $4
) RETURNING *;

-- name: UpgradeUserHero :one
UPDATE user_heroes
SET level = level + 1
WHERE user_id = $1 AND hero_id = $2
RETURNING *;

-- name: AddUserCoins :one
UPDATE users
SET coins = coins + sqlc.arg('amount')::int
WHERE id = sqlc.arg('user_id')::int
RETURNING coins;

-- name: SubtractUserCoins :one
UPDATE users
SET coins = coins - sqlc.arg('amount')::int
WHERE id = sqlc.arg('user_id')::int AND coins >= sqlc.arg('amount')::int
RETURNING coins;

-- name: AddUserChallengePoints :one
UPDATE users
SET challenge_points = challenge_points + sqlc.arg('amount')::int
WHERE id = sqlc.arg('user_id')::int
RETURNING challenge_points;

-- name: SubtractUserChallengePoints :one
UPDATE users
SET challenge_points = challenge_points - sqlc.arg('amount')::int
WHERE id = sqlc.arg('user_id')::int AND challenge_points >= sqlc.arg('amount')::int
RETURNING challenge_points;
