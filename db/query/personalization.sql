-- name: CreatePersonalizationLog :one
INSERT INTO personalization_logs (
    user_id, plan_id, trigger_type, decision_data
) VALUES (
    $1, $2, $3, $4
) RETURNING *;

-- name: GetLatestPersonalizationLog :one
SELECT * FROM personalization_logs
WHERE user_id = $1
ORDER BY created_at DESC
LIMIT 1;

-- name: GetPersonalizationLogByPlanID :one
SELECT * FROM personalization_logs
WHERE user_id = $1 AND plan_id = $2
ORDER BY created_at DESC
LIMIT 1;

-- name: CreateSuggestion :one
INSERT INTO personalization_suggestions (
    user_id, suggestion_type, title, body, payload
) VALUES (
    $1, $2, $3, $4, $5
) RETURNING *;
