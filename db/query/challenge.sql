-- name: ListActiveChallenges :many
SELECT id, slug, title, description, kind, visibility, starts_at, ends_at, is_active, created_by, created_at, updated_at, cadence, reward_title, reward_description, discussion_forum_id
FROM challenges
WHERE is_active = TRUE
  AND starts_at <= sqlc.arg('now_ts')::timestamp
  AND ends_at >= sqlc.arg('now_ts')::timestamp
ORDER BY starts_at ASC, id ASC
LIMIT sqlc.arg('limit')::int
OFFSET sqlc.arg('offset')::int;

-- name: CountActiveChallenges :one
SELECT COUNT(*)
FROM challenges
WHERE is_active = TRUE
  AND starts_at <= sqlc.arg('now_ts')::timestamp
  AND ends_at >= sqlc.arg('now_ts')::timestamp;

-- name: GetChallengeByID :one
SELECT *
FROM challenges
WHERE id = $1;

-- name: GetParticipant :one
SELECT *
FROM challenge_participants
WHERE challenge_id = sqlc.arg('challenge_id')::int
  AND user_id = sqlc.arg('user_id')::int
LIMIT 1;

-- name: CreateParticipant :one
INSERT INTO challenge_participants (
    challenge_id,
    user_id,
    status
)
VALUES (
    sqlc.arg('challenge_id')::int,
    sqlc.arg('user_id')::int,
    COALESCE(sqlc.narg('status')::varchar, 'JOINED')
)
RETURNING *;

-- name: CountParticipants :one
SELECT COUNT(*)
FROM challenge_participants
WHERE challenge_id = $1
  AND status = 'JOINED';

-- name: UpsertDailyCheckin :one
INSERT INTO challenge_checkins (
    challenge_id,
    user_id,
    checkin_date,
    value,
    note
)
VALUES (
    sqlc.arg('challenge_id')::int,
    sqlc.arg('user_id')::int,
    sqlc.arg('checkin_date')::date,
    sqlc.arg('value')::int,
    sqlc.narg('note')::text
)
ON CONFLICT (challenge_id, user_id, checkin_date)
DO UPDATE SET
    value = EXCLUDED.value,
    note = EXCLUDED.note
RETURNING *;

-- name: CountUserCheckins :one
SELECT COUNT(DISTINCT checkin_date)
FROM challenge_checkins
WHERE challenge_id = sqlc.arg('challenge_id')::int
  AND user_id = sqlc.arg('user_id')::int;

-- name: SumUserCheckinValue :one
SELECT COALESCE(SUM(value), 0)::bigint
FROM challenge_checkins
WHERE challenge_id = sqlc.arg('challenge_id')::int
  AND user_id = sqlc.arg('user_id')::int;

-- name: ListUserCheckins :many
SELECT *
FROM challenge_checkins
WHERE challenge_id = sqlc.arg('challenge_id')::int
  AND user_id = sqlc.arg('user_id')::int
ORDER BY checkin_date DESC, id DESC
LIMIT sqlc.arg('limit')::int
OFFSET sqlc.arg('offset')::int;

-- name: CountLeaderboardEntries :one
SELECT COUNT(*)
FROM (
    SELECT cc.user_id
    FROM challenge_checkins AS cc
    JOIN challenge_participants AS cp
        ON cp.challenge_id = cc.challenge_id
       AND cp.user_id = cc.user_id
    WHERE cc.challenge_id = sqlc.arg('challenge_id')::int
      AND cp.status = 'JOINED'
    GROUP BY cc.user_id
) AS leaderboard_users;

-- name: LeaderboardByCheckins :many
SELECT
    cc.user_id,
    u.first_name,
    u.last_name,
    u.profile_picture_url,
    COUNT(DISTINCT cc.checkin_date)::bigint AS checkin_days,
    SUM(cc.value)::bigint AS total_value,
    MAX(cc.checkin_date) AS last_checkin_date
FROM challenge_checkins AS cc
JOIN challenge_participants AS cp
    ON cp.challenge_id = cc.challenge_id
   AND cp.user_id = cc.user_id
JOIN users AS u
    ON u.id = cc.user_id
WHERE cc.challenge_id = sqlc.arg('challenge_id')::int
  AND cp.status = 'JOINED'
GROUP BY cc.user_id, u.first_name, u.last_name, u.profile_picture_url
ORDER BY
    checkin_days DESC,
    total_value DESC,
    last_checkin_date DESC NULLS LAST,
    cc.user_id ASC
LIMIT sqlc.arg('limit')::int
OFFSET sqlc.arg('offset')::int;

-- name: CreateChallengeBoss :exec
INSERT INTO challenge_bosses (challenge_id, boss_id)
VALUES ($1, $2)
ON CONFLICT DO NOTHING;

-- name: DeleteChallengeBoss :exec
DELETE FROM challenge_bosses
WHERE challenge_id = $1 AND boss_id = $2;

-- name: ListChallengeBosses :many
SELECT b.* 
FROM bosses b
JOIN challenge_bosses cb ON cb.boss_id = b.id
WHERE cb.challenge_id = $1;

-- name: CreateChallengeSoundtrack :exec
INSERT INTO challenge_soundtracks (challenge_id, soundtrack_id)
VALUES ($1, $2)
ON CONFLICT DO NOTHING;

-- name: DeleteChallengeSoundtrack :exec
DELETE FROM challenge_soundtracks
WHERE challenge_id = $1 AND soundtrack_id = $2;

-- name: ListChallengeSoundtracks :many
SELECT s.* 
FROM soundtracks s
JOIN challenge_soundtracks cs ON cs.soundtrack_id = s.id
WHERE cs.challenge_id = $1;

-- name: CreateChallenge :one
INSERT INTO challenges (
    slug, title, description, kind, visibility, starts_at, ends_at, is_active, created_by, cadence, reward_title, reward_description, discussion_forum_id
) VALUES (
    $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13
) RETURNING *;
