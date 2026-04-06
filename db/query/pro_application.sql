-- name: CreateProApplication :one
INSERT INTO professional_applications (
    user_id,
    requested_role,
    license_number,
    issuing_authority,
    license_document_url,
    specialty
) VALUES (
    $1, $2, $3, $4, $5, $6
) RETURNING *;

-- name: ListApplicationsByStatus :many
SELECT * FROM professional_applications
WHERE (sqlc.narg(status)::application_status IS NULL OR status = sqlc.narg(status))
ORDER BY created_at ASC;

-- name: GetApplicationByID :one
SELECT * FROM professional_applications
WHERE id = $1;

-- name: ReviewApplication :one
UPDATE professional_applications
SET
    status = $2,
    staff_note = $3,
    reviewed_by = $4,
    reviewed_at = NOW(),
    updated_at = NOW()
WHERE id = $1
RETURNING *;

-- name: CreateProfessionalProfile :one
INSERT INTO professional_profiles (
    user_id,
    specialty,
    license_number,
    issuing_authority
) VALUES (
    $1, $2, $3, $4
) ON CONFLICT (user_id) DO UPDATE SET
    specialty = EXCLUDED.specialty,
    license_number = EXCLUDED.license_number,
    issuing_authority = EXCLUDED.issuing_authority,
    updated_at = NOW()
RETURNING *;

-- name: GetProProfileByUserID :one
SELECT * FROM professional_profiles
WHERE user_id = $1;

-- name: GetProApplicationByUserID :one
SELECT * FROM professional_applications
WHERE user_id = $1
ORDER BY created_at DESC
LIMIT 1;
