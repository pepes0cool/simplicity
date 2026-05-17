-- name: CreateVoucherCode :one
INSERT INTO voucher_codes (
    code,
    voucher_type,
    active,
    starts_at,
    expires_at,
    max_redemptions,
    per_user_limit,
    duration_days,
    duration_hours,
    feature_key,
    plan_id,
    credit_amount,
    discount_percent,
    applies_to_all_plans,
    created_by_user_id
) VALUES (
    $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15
) RETURNING *;

-- name: GetVoucherCode :one
SELECT *
FROM voucher_codes
WHERE id = $1
LIMIT 1;

-- name: GetVoucherCodeByCodeForUpdate :one
SELECT *
FROM voucher_codes
WHERE code = $1
LIMIT 1
FOR UPDATE;

-- name: ListVoucherCodes :many
SELECT *
FROM voucher_codes
ORDER BY id DESC
LIMIT $1
OFFSET $2;

-- name: UpdateVoucherCodeActive :one
UPDATE voucher_codes
SET
    active = $2,
    updated_at = NOW()
WHERE id = $1
RETURNING *;

-- name: CreateVoucherRedemption :one
INSERT INTO voucher_redemptions (
    voucher_id,
    user_id,
    redeemed_at
) VALUES (
    $1, $2, $3
) RETURNING *;

-- name: CountVoucherRedemptions :one
SELECT count(*)
FROM voucher_redemptions
WHERE voucher_id = $1
  AND status <> 'CANCELED';

-- name: CountVoucherRedemptionsByUser :one
SELECT count(*)
FROM voucher_redemptions
WHERE voucher_id = $1
  AND user_id = $2
  AND status <> 'CANCELED';

-- name: CreateVoucherCheckoutReservation :one
INSERT INTO voucher_redemptions (
    voucher_id,
    user_id,
    redeemed_at,
    status,
    payment_id
) VALUES (
    $1, $2, $3, $4, $5
) RETURNING *;

-- name: CompleteVoucherRedemptionsByPaymentID :many
UPDATE voucher_redemptions
SET
    status = 'COMPLETED'
WHERE payment_id = $1
  AND status = 'PENDING'
RETURNING *;

-- name: CancelVoucherRedemptionsByPaymentID :many
UPDATE voucher_redemptions
SET
    status = 'CANCELED'
WHERE payment_id = $1
  AND status = 'PENDING'
RETURNING *;
