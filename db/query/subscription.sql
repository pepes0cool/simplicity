-- name: CreateSubscriptionFeature :one
INSERT INTO subscription_features (
    machine_name, display_name, description
) VALUES (
             $1, $2, $3
         ) RETURNING *;

-- name: GetSubscriptionFeature :one
SELECT * FROM subscription_features WHERE machine_name = $1 LIMIT 1;

-- name: ListSubscriptionFeatures :many
SELECT * FROM subscription_features ORDER BY machine_name;

-- name: DeleteSubscriptionFeature :exec
DELETE FROM subscription_features WHERE machine_name = $1;

-- name: CheckSubscriptionFeaturesExist :one
SELECT count(*) = cardinality($1::text[]) AS all_exist
FROM subscription_features
WHERE machine_name = ANY($1::text[]);

-- name: CreatePlan :one
INSERT INTO plans (
    name,
    price,
    billing_cycle,
    features,
    description,
    currency,
    display_order,
    highlight_badge,
    is_active
) VALUES (
             $1, $2, $3, $4, $5, $6, $7, $8, $9
         ) RETURNING *;

-- name: GetPlan :one
SELECT * FROM plans
WHERE id = $1 LIMIT 1;

-- name: GetPlanByName :one
SELECT * FROM plans
WHERE name = $1 LIMIT 1;

-- name: ListPlans :many
SELECT * FROM plans
ORDER BY display_order, id
LIMIT $1
OFFSET $2;

-- name: ListActivePlans :many
SELECT * FROM plans
WHERE is_active = true
ORDER BY display_order, id
LIMIT $1
OFFSET $2;

-- name: UpdatePlan :one
UPDATE plans
SET
    name = COALESCE(sqlc.narg(name), name),
    price = COALESCE(sqlc.narg(price), price),
    billing_cycle = COALESCE(sqlc.narg(billing_cycle), billing_cycle),
    features = COALESCE(sqlc.narg(features), features),
    description = COALESCE(sqlc.narg(description), description),
    currency = COALESCE(sqlc.narg(currency), currency),
    display_order = COALESCE(sqlc.narg(display_order), display_order),
    highlight_badge = COALESCE(sqlc.narg(highlight_badge), highlight_badge),
    is_active = COALESCE(sqlc.narg(is_active), is_active),
    updated_at = NOW()
WHERE id = sqlc.arg(id)
RETURNING *;

-- name: DeletePlan :exec
DELETE FROM plans WHERE id = $1;

-- name: CreateSubscription :one
INSERT INTO subscriptions (
    user_id,
    plan_id,
    start_date,
    end_date,
    status,
    auto_renew
) VALUES (
             $1, $2, $3, $4, $5, $6
         ) RETURNING *;

-- name: GetSubscription :one
SELECT * FROM subscriptions
WHERE id = $1 LIMIT 1;

-- name: UpdateSubscription :one
UPDATE subscriptions
SET
    plan_id = COALESCE(sqlc.narg(plan_id), plan_id),
    end_date = COALESCE(sqlc.narg(end_date), end_date),
    status = COALESCE(sqlc.narg(status), status),
    auto_renew = COALESCE(sqlc.narg(auto_renew), auto_renew),
    updated_at = NOW()
WHERE id = sqlc.arg(id)
RETURNING *;

-- name: CreatePayment :one
INSERT INTO payments (
    subscription_id,
    amount,
    payment_date,
    payment_method,
    status,
    gateway_transaction_id
) VALUES (
             $1, $2, $3, $4, $5, $6
         ) RETURNING *;

-- name: GetPayment :one
SELECT * FROM payments
WHERE id = $1 LIMIT 1;

-- name: ListPaymentsBySubscription :many
SELECT *
FROM payments
WHERE subscription_id = $1
ORDER BY created_at DESC NULLS LAST, id DESC;

-- name: UpdatePayment :one
UPDATE payments
SET
    status = COALESCE(sqlc.narg(status), status),
    gateway_transaction_id = COALESCE(sqlc.narg(gateway_transaction_id), gateway_transaction_id),
    updated_at = NOW()
WHERE id = sqlc.arg(id)
RETURNING *;

-- name: UpdatePaymentCheckoutPricing :one
UPDATE payments
SET
    voucher_id = sqlc.narg(voucher_id),
    catalog_amount = sqlc.arg(catalog_amount),
    discount_amount = sqlc.arg(discount_amount),
    discount_percent = sqlc.arg(discount_percent),
    updated_at = NOW()
WHERE id = sqlc.arg(id)
RETURNING *;

-- name: UpdatePaymentStatus :one
UPDATE payments
SET
    status = $2,
    updated_at = NOW()
WHERE id = $1
RETURNING *;

-- name: CreateInvoice :one
INSERT INTO invoices (
    payment_id,
    issue_date,
    total_amount,
    status
) VALUES (
             $1, $2, $3, $4
         ) RETURNING *;

-- name: GetInvoice :one
SELECT * FROM invoices
WHERE id = $1 LIMIT 1;

-- name: UpdateInvoiceStatus :one
UPDATE invoices
SET
    status = $2,
    updated_at = NOW()
WHERE id = $1
RETURNING *;

-- name: ExpireActiveSubscriptionsDueBefore :many
UPDATE subscriptions
SET
    status = 'EXPIRED',
    updated_at = NOW()
WHERE status = 'ACTIVE'
  AND end_date IS NOT NULL
  AND end_date <= $1
RETURNING *;

-- name: ListSubscriptionsEndingBetween :many
SELECT
    s.id,
    s.user_id,
    s.plan_id,
    s.start_date,
    s.end_date,
    s.status,
    s.auto_renew,
    s.created_at,
    s.updated_at,
    p.name AS plan_name,
    p.billing_cycle
FROM subscriptions s
JOIN plans p ON p.id = s.plan_id
WHERE s.status = 'ACTIVE'
  AND s.end_date IS NOT NULL
  AND s.end_date > sqlc.arg(start_time)
  AND s.end_date <= sqlc.arg(end_time)
ORDER BY s.end_date ASC, s.id ASC;

-- name: GetActiveSubscriptionByUserAndPlan :one
SELECT * FROM subscriptions
WHERE user_id = $1
  AND plan_id = $2
  AND status = 'ACTIVE'
  AND (end_date IS NULL OR end_date > NOW())
LIMIT 1;

-- name: GetLatestPendingCheckoutByUserAndPlan :one
SELECT
    s.id AS subscription_id,
    s.user_id,
    s.plan_id,
    s.status AS subscription_status,
    s.start_date,
    s.end_date,
    s.auto_renew,
    p.id AS payment_id,
    p.amount,
    p.catalog_amount,
    p.discount_amount,
    p.discount_percent,
    p.voucher_id,
    p.payment_method,
    p.gateway_transaction_id,
    p.status AS payment_status,
    p.created_at AS payment_created_at,
    p.updated_at AS payment_updated_at
FROM subscriptions s
JOIN payments p ON p.subscription_id = s.id
WHERE s.user_id = $1
  AND s.plan_id = $2
  AND s.status = 'PENDING'
  AND p.status = 'PENDING'
ORDER BY p.created_at DESC NULLS LAST, p.id DESC
LIMIT 1;

-- name: ListExpiredPendingCheckouts :many
SELECT
    s.id AS subscription_id,
    s.user_id,
    s.plan_id,
    s.status AS subscription_status,
    s.start_date,
    s.end_date,
    s.auto_renew,
    p.id AS payment_id,
    p.amount,
    p.catalog_amount,
    p.discount_amount,
    p.discount_percent,
    p.voucher_id,
    p.payment_method,
    p.gateway_transaction_id,
    p.status AS payment_status,
    p.created_at AS payment_created_at,
    p.updated_at AS payment_updated_at
FROM subscriptions s
JOIN payments p ON p.subscription_id = s.id
WHERE s.status = 'PENDING'
  AND p.status = 'PENDING'
  AND p.created_at IS NOT NULL
  AND p.created_at <= $1
ORDER BY p.created_at ASC NULLS LAST, p.id ASC;

-- name: GetLatestSubscriptionPaymentByUserAndPlan :one
SELECT
    s.id AS subscription_id,
    s.user_id,
    s.plan_id,
    s.status AS subscription_status,
    s.start_date,
    s.end_date,
    s.auto_renew,
    p.id AS payment_id,
    p.amount,
    p.catalog_amount,
    p.discount_amount,
    p.discount_percent,
    p.voucher_id,
    p.payment_method,
    p.gateway_transaction_id,
    p.status AS payment_status,
    p.created_at AS payment_created_at,
    p.updated_at AS payment_updated_at
FROM subscriptions s
LEFT JOIN payments p ON p.subscription_id = s.id
WHERE s.user_id = $1
  AND s.plan_id = $2
ORDER BY s.created_at DESC NULLS LAST, p.created_at DESC NULLS LAST, p.id DESC NULLS LAST
LIMIT 1;

-- name: ListUserSubscriptions :many
SELECT 
    s.id, 
    s.user_id, 
    s.plan_id, 
    s.status, 
    s.start_date, 
    s.end_date, 
    s.auto_renew, 
    p.name as plan_name, 
    p.price as plan_price, 
    p.billing_cycle as plan_billing_cycle
FROM subscriptions s
JOIN plans p ON s.plan_id = p.id
WHERE s.user_id = $1
ORDER BY s.created_at DESC;
