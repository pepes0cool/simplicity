package db

import (
	"context"
)

type AIPlanRecommendationCandidate struct {
	UserID int32
	Plan   AiPlan
}

type MealPlanRecommendationCandidate struct {
	UserID   int32
	MealPlan MealPlan
}

type WorkoutRecommendationCandidate struct {
	UserID  int32
	Workout Workout
}

const listAIPlanRecommendationCandidates = `
SELECT
    ap.user_id,
    ap.id, ap.user_id, ap.title, ap.summary, ap.status, ap.source, ap.is_current, ap.is_recommended,
    ap.adjusted_from_plan_id, ap.adjustment_type, ap.primary_goal, ap.sessions_per_week,
    ap.daily_target_calories, ap.daily_target_protein_g, ap.daily_target_carbs_g, ap.daily_target_fat_g,
    ap.start_date, ap.end_date, ap.created_at, ap.updated_at
FROM ai_plans AS ap
LEFT JOIN user_settings AS us ON us.user_id = ap.user_id
WHERE ap.status = 'ACTIVE'
  AND ap.is_recommended = true
  AND COALESCE(us.push_notifications_enabled, true) = true
  AND EXISTS (
      SELECT 1
      FROM device_push_tokens AS dpt
      WHERE dpt.user_id = ap.user_id
        AND dpt.is_active = true
  )
ORDER BY ap.updated_at DESC, ap.id DESC
LIMIT $1
`

func (store *SQLStore) ListAIPlanRecommendationCandidates(ctx context.Context, limit int32) ([]AIPlanRecommendationCandidate, error) {
	rows, err := store.db.QueryContext(ctx, listAIPlanRecommendationCandidates, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	items := []AIPlanRecommendationCandidate{}
	for rows.Next() {
		var item AIPlanRecommendationCandidate
		if err := rows.Scan(
			&item.UserID,
			&item.Plan.ID,
			&item.Plan.UserID,
			&item.Plan.Title,
			&item.Plan.Summary,
			&item.Plan.Status,
			&item.Plan.Source,
			&item.Plan.IsCurrent,
			&item.Plan.IsRecommended,
			&item.Plan.AdjustedFromPlanID,
			&item.Plan.AdjustmentType,
			&item.Plan.PrimaryGoal,
			&item.Plan.SessionsPerWeek,
			&item.Plan.DailyTargetCalories,
			&item.Plan.DailyTargetProteinG,
			&item.Plan.DailyTargetCarbsG,
			&item.Plan.DailyTargetFatG,
			&item.Plan.StartDate,
			&item.Plan.EndDate,
			&item.Plan.CreatedAt,
			&item.Plan.UpdatedAt,
		); err != nil {
			return nil, err
		}
		items = append(items, item)
	}

	if err := rows.Err(); err != nil {
		return nil, err
	}
	return items, nil
}

const listMealPlanRecommendationCandidates = `
SELECT
    mp.created_for,
    mp.id, mp.title, mp.description, mp.creator_id, mp.is_public, mp.total_calories, mp.diet_tags,
    mp.created_at, mp.updated_at, mp.created_for, mp.image_url, mp.source_ai_plan_id, mp.source_ai_plan_day_number,
    mp.source, mp.is_current, mp.is_recommended
FROM meal_plans AS mp
LEFT JOIN user_settings AS us ON us.user_id = mp.created_for
WHERE mp.created_for IS NOT NULL
  AND mp.source = 'AI_GENERATED'
  AND mp.is_recommended = true
  AND COALESCE(us.push_notifications_enabled, true) = true
  AND EXISTS (
      SELECT 1
      FROM device_push_tokens AS dpt
      WHERE dpt.user_id = mp.created_for
        AND dpt.is_active = true
  )
ORDER BY mp.updated_at DESC, mp.id DESC
LIMIT $1
`

func (store *SQLStore) ListMealPlanRecommendationCandidates(ctx context.Context, limit int32) ([]MealPlanRecommendationCandidate, error) {
	rows, err := store.db.QueryContext(ctx, listMealPlanRecommendationCandidates, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	items := []MealPlanRecommendationCandidate{}
	for rows.Next() {
		var item MealPlanRecommendationCandidate
		if err := rows.Scan(
			&item.UserID,
			&item.MealPlan.ID,
			&item.MealPlan.Title,
			&item.MealPlan.Description,
			&item.MealPlan.CreatorID,
			&item.MealPlan.IsPublic,
			&item.MealPlan.TotalCalories,
			&item.MealPlan.DietTags,
			&item.MealPlan.CreatedAt,
			&item.MealPlan.UpdatedAt,
			&item.MealPlan.CreatedFor,
			&item.MealPlan.ImageUrl,
			&item.MealPlan.SourceAiPlanID,
			&item.MealPlan.SourceAiPlanDayNumber,
			&item.MealPlan.Source,
			&item.MealPlan.IsCurrent,
			&item.MealPlan.IsRecommended,
		); err != nil {
			return nil, err
		}
		items = append(items, item)
	}

	if err := rows.Err(); err != nil {
		return nil, err
	}
	return items, nil
}

const listWorkoutRecommendationCandidates = `
SELECT
    u.id,
    w.id, w.title, w.description, w.difficulty, w.category, w.duration_min, w.calories_burned,
    w.created_by, w.created_for, w.published, w.image_url, w.like_count, w.dislike_count, w.created_at
FROM users AS u
LEFT JOIN user_settings AS us ON us.user_id = u.id
JOIN LATERAL (
    SELECT w.*
    FROM workouts AS w
    WHERE w.published = true
      AND NOT EXISTS (
          SELECT 1
          FROM workout_sessions AS ws
          WHERE ws.user_id = u.id
            AND ws.workout_id = w.id
            AND ws.start_time >= NOW() - INTERVAL '14 days'
      )
    ORDER BY w.like_count DESC NULLS LAST, w.created_at DESC, w.id DESC
    LIMIT 1
) AS w ON true
WHERE COALESCE(us.push_notifications_enabled, true) = true
  AND EXISTS (
      SELECT 1
      FROM device_push_tokens AS dpt
      WHERE dpt.user_id = u.id
        AND dpt.is_active = true
  )
ORDER BY u.id ASC
LIMIT $1
`

func (store *SQLStore) ListWorkoutRecommendationCandidates(ctx context.Context, limit int32) ([]WorkoutRecommendationCandidate, error) {
	rows, err := store.db.QueryContext(ctx, listWorkoutRecommendationCandidates, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	items := []WorkoutRecommendationCandidate{}
	for rows.Next() {
		var item WorkoutRecommendationCandidate
		if err := rows.Scan(
			&item.UserID,
			&item.Workout.ID,
			&item.Workout.Title,
			&item.Workout.Description,
			&item.Workout.Difficulty,
			&item.Workout.Category,
			&item.Workout.DurationMin,
			&item.Workout.CaloriesBurned,
			&item.Workout.CreatedBy,
			&item.Workout.CreatedFor,
			&item.Workout.Published,
			&item.Workout.ImageUrl,
			&item.Workout.LikeCount,
			&item.Workout.DislikeCount,
			&item.Workout.CreatedAt,
		); err != nil {
			return nil, err
		}
		items = append(items, item)
	}

	if err := rows.Err(); err != nil {
		return nil, err
	}
	return items, nil
}
