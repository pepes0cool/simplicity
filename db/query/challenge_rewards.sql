-- name: CreateChallengeReward :one
INSERT INTO challenge_rewards (
    challenge_id,
    title,
    description,
    trigger_type,
    trigger_threshold,
    reward_type,
    feature_machine_name,
    duration_days,
    duration_hours,
    credit_amount,
    sort_order,
    is_active,
    metadata
) VALUES (
    $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13
) RETURNING *;

-- name: ListChallengeRewardsByChallengeID :many
SELECT *
FROM challenge_rewards
WHERE challenge_id = $1
  AND is_active = TRUE
ORDER BY sort_order ASC, id ASC;

-- name: CreateChallengeRewardClaim :one
INSERT INTO challenge_reward_claims (
    challenge_reward_id,
    challenge_id,
    user_id,
    source_reference,
    claimed_at,
    metadata
) VALUES (
    $1, $2, $3, $4, $5, $6
)
ON CONFLICT (challenge_reward_id, user_id)
DO NOTHING
RETURNING *;

-- name: FinalizeChallengeRewardClaim :one
UPDATE challenge_reward_claims
SET
    feature_entitlement_grant_id = $2,
    feature_credit_grant_id = $3,
    metadata = $4,
    updated_at = NOW()
WHERE id = $1
RETURNING *;

-- name: ListChallengeRewardClaimsByChallengeAndUser :many
SELECT *
FROM challenge_reward_claims
WHERE challenge_id = $1
  AND user_id = $2
ORDER BY claimed_at DESC, id DESC;
