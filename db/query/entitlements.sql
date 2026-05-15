-- name: CreateFeatureEntitlementGrant :one
INSERT INTO feature_entitlement_grants (
    user_id,
    feature_machine_name,
    source_type,
    source_reference,
    voucher_redemption_id,
    granted_by_user_id,
    starts_at,
    expires_at,
    metadata
) VALUES (
    $1, $2, $3, $4, $5, $6, $7, $8, $9
) RETURNING *;

-- name: ListActiveFeatureEntitlementGrantsForUser :many
SELECT *
FROM feature_entitlement_grants
WHERE user_id = $1
  AND starts_at <= sqlc.arg(now_ts)
  AND (expires_at IS NULL OR expires_at > sqlc.arg(now_ts))
ORDER BY feature_machine_name, expires_at DESC NULLS LAST, id DESC;

-- name: CreateFeatureCreditGrant :one
INSERT INTO feature_credit_grants (
    user_id,
    feature_machine_name,
    source_type,
    source_reference,
    voucher_redemption_id,
    granted_by_user_id,
    total_credits,
    remaining_credits,
    starts_at,
    expires_at,
    metadata
) VALUES (
    $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11
) RETURNING *;

-- name: GetFeatureCreditGrant :one
SELECT *
FROM feature_credit_grants
WHERE id = $1
LIMIT 1;

-- name: UpdateFeatureCreditGrantRemainingCredits :one
UPDATE feature_credit_grants
SET
    remaining_credits = sqlc.arg(remaining_credits),
    updated_at = NOW()
WHERE id = sqlc.arg(id)
RETURNING *;

-- name: ListActiveFeatureCreditGrantsForUser :many
SELECT *
FROM feature_credit_grants
WHERE user_id = $1
  AND remaining_credits > 0
  AND starts_at <= sqlc.arg(now_ts)
  AND (expires_at IS NULL OR expires_at > sqlc.arg(now_ts))
ORDER BY feature_machine_name, expires_at ASC NULLS LAST, id ASC;

-- name: ListActiveSubscriptionEntitlementsForUser :many
SELECT
    s.id AS subscription_id,
    s.plan_id,
    s.status,
    s.start_date,
    s.end_date,
    s.auto_renew,
    p.name AS plan_name,
    p.billing_cycle AS plan_billing_cycle,
    p.features
FROM subscriptions s
JOIN plans p ON p.id = s.plan_id
WHERE s.user_id = $1
  AND s.status = 'ACTIVE'
  AND (s.end_date IS NULL OR s.end_date > sqlc.arg(now_ts))
ORDER BY s.end_date DESC NULLS LAST, s.id DESC;
