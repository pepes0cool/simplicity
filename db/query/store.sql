-- name: CreateStoreItem :one
INSERT INTO store_items (
    name, description, image_urls, price_points, stock, is_active
) VALUES (
    $1, $2, $3, $4, $5, $6
) RETURNING *;

-- name: InitializeStoreItem :one
INSERT INTO store_items (
    name, price_points, stock, is_active, uuid
) VALUES (
    'PENDING', 0, 0, false, $1
) RETURNING *;

-- name: FinalizeStoreItem :one
UPDATE store_items
SET
    name = $2,
    description = $3,
    image_urls = $4,
    price_points = $5,
    stock = $6,
    is_active = $7
WHERE uuid = $1
RETURNING *;

-- name: GetStoreItem :one
SELECT * FROM store_items WHERE id = $1 LIMIT 1;

-- name: GetStoreItemByUuid :one
SELECT * FROM store_items WHERE uuid = $1 LIMIT 1;

-- name: ListStoreItems :many
SELECT * FROM store_items 
WHERE is_active = true AND stock > 0
ORDER BY id 
LIMIT $1 OFFSET $2;

-- name: UpdateStoreItem :one
UPDATE store_items
SET
    name = COALESCE(sqlc.narg('name')::varchar, name),
    description = COALESCE(sqlc.narg('description')::text, description),
    image_urls = COALESCE(sqlc.narg('image_urls')::text[], image_urls),
    price_points = COALESCE(sqlc.narg('price_points')::int, price_points),
    stock = COALESCE(sqlc.narg('stock')::int, stock),
    is_active = COALESCE(sqlc.narg('is_active')::boolean, is_active)
WHERE uuid = sqlc.arg('uuid')::uuid
RETURNING *;

-- name: DeleteStoreItem :exec
DELETE FROM store_items WHERE uuid = $1;

-- name: CreateUserRedemption :one
INSERT INTO user_redemptions (
    user_id, store_item_id, status, shipping_address, full_name, phone_number
) VALUES (
    $1, $2, $3, $4, $5, $6
) RETURNING *;

-- name: ListUserRedemptions :many
SELECT * FROM user_redemptions WHERE user_id = $1 ORDER BY created_at DESC LIMIT $2 OFFSET $3;

-- name: UpdateRedemptionStatus :one
UPDATE user_redemptions
SET status = $2, updated_at = NOW()
WHERE id = $1
RETURNING *;

-- name: DecreaseStoreItemStock :one
UPDATE store_items
SET stock = stock - 1
WHERE id = $1 AND stock > 0
RETURNING stock;
