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

-- name: ListUserSuggestions :many
SELECT * FROM personalization_suggestions
WHERE user_id = $1
  AND (status = 'pending' OR created_at >= sqlc.arg('since'))
ORDER BY (status = 'pending') DESC, created_at DESC;

-- name: GetSuggestionByID :one
SELECT * FROM personalization_suggestions
WHERE id = $1;

-- name: CountPendingSuggestionsByType :one
SELECT COUNT(*)::int FROM personalization_suggestions
WHERE user_id = $1
  AND suggestion_type = $2
  AND status = 'pending';

-- name: UpdateSuggestionOutcome :one
UPDATE personalization_suggestions
SET status = sqlc.arg('status'),
    outcome_reason = sqlc.narg('outcome_reason'),
    responded_at = now(),
    resolved_at = now(),
    updated_at = now()
WHERE id = sqlc.arg('id')
  AND user_id = sqlc.arg('user_id')
RETURNING *;

-- name: SumLoggedNutritionByDay :many
SELECT log_date::date AS log_date,
       SUM(calories_logged)::float AS total_calories
FROM user_nutrition_logs
WHERE user_id = $1
  AND status = 'LOGGED'
  AND log_date >= sqlc.arg('start_date')
  AND log_date <= sqlc.arg('end_date')
GROUP BY log_date
ORDER BY log_date;

-- name: CountCompletedWorkoutSessionsSince :one
SELECT COUNT(*)::int FROM workout_sessions
WHERE user_id = $1
  AND end_time IS NOT NULL
  AND end_time >= sqlc.arg('since');
