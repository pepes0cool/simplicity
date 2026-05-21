package api

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"log"
	"time"

	db "github.com/pepes0cool/simplicity/db/sqlc"
)

const (
	suggestionTypeMacroAdjustment   = "macro_adjustment"
	suggestionTypeWorkoutAdjustment = "workout_adjustment"
	suggestionTypeAdherenceCoaching = "adherence_coaching"
)

// suggestionDraft is a candidate suggestion produced by the rules engine before
// duplicate checks and persistence.
type suggestionDraft struct {
	Type    string
	Title   string
	Body    string
	Payload map[string]any
}

// PersonalizationEvalResult summarizes the outcome of evaluating a single user.
type PersonalizationEvalResult struct {
	UserID           int32  `json:"user_id"`
	Generated        int    `json:"generated"`
	SkippedDuplicate int    `json:"skipped_duplicate"`
	Reason           string `json:"reason,omitempty"`
}

// decidePersonalizationSuggestions applies the Phase 2 rule set to the extracted
// signals and returns the candidate suggestions. It is pure (no DB access) so it
// can be unit-tested in isolation.
//
// Implemented rules:
//   - Weight stall (goal = weight loss) + high nutrition adherence (>= 0.8)
//     => macro_adjustment: reduce calories 100-150 kcal.
//   - Low nutrition adherence (< 0.5) => adherence_coaching: simplify meal plan.
//   - Low workout completion (< 0.6) => workout_adjustment: reduce volume.
//
// RPE/fatigue and body-composition rules are intentionally not implemented in
// this phase because the schema lacks the required fields (see Phase 2 spec).
func decidePersonalizationSuggestions(
	goal db.UserGoal,
	dailyTargetCalories int32,
	weight WeightTrendSignal,
	nutrition NutritionAdherenceSignal,
	workout WorkoutCompletionSignal,
) []suggestionDraft {
	var drafts []suggestionDraft

	if goal == db.UserGoalWEIGHTLOSS &&
		weight.SufficientData && weight.IsStalled &&
		nutrition.SufficientData && nutrition.AdherenceScore >= 0.8 {
		newTarget := dailyTargetCalories - 125
		drafts = append(drafts, suggestionDraft{
			Type:  suggestionTypeMacroAdjustment,
			Title: "Reduce daily calories to break the stall",
			Body: fmt.Sprintf(
				"Your weight has plateaued (%.2f%% change over 14 days) while your nutrition adherence is high (%.0f%%). A small calorie reduction can restart progress.",
				weight.DeltaPct, nutrition.AdherenceScore*100,
			),
			Payload: map[string]any{
				"action":          "reduce_calories",
				"delta_kcal_min":  100,
				"delta_kcal_max":  150,
				"current_target":  dailyTargetCalories,
				"suggested_target": newTarget,
				"weight_delta_pct": weight.DeltaPct,
				"adherence_score":  nutrition.AdherenceScore,
			},
		})
	}

	if nutrition.SufficientData && nutrition.AdherenceScore < 0.5 {
		drafts = append(drafts, suggestionDraft{
			Type:  suggestionTypeAdherenceCoaching,
			Title: "Let's simplify your meal plan",
			Body: fmt.Sprintf(
				"Your nutrition adherence is low (%.0f%% of logged days on target). Simplifying your meal plan or adding reminders can make it easier to stay consistent.",
				nutrition.AdherenceScore*100,
			),
			Payload: map[string]any{
				"action":          "simplify_meal_plan",
				"adherence_score": nutrition.AdherenceScore,
				"logged_days":     nutrition.LoggedDays,
			},
		})
	}

	if workout.SufficientData && workout.CompletionRatio < 0.6 {
		drafts = append(drafts, suggestionDraft{
			Type:  suggestionTypeWorkoutAdjustment,
			Title: "Adjust your training volume",
			Body: fmt.Sprintf(
				"You completed %d of %d planned sessions this week (%.0f%%). Reducing volume or rescheduling can help you stay on track.",
				workout.SessionsDone, workout.SessionsTarget, workout.CompletionRatio*100,
			),
			Payload: map[string]any{
				"action":           "reduce_volume",
				"completion_ratio": workout.CompletionRatio,
				"sessions_done":    workout.SessionsDone,
				"sessions_target":  workout.SessionsTarget,
			},
		})
	}

	return drafts
}

// evaluateUserPersonalization gathers signals for a single user, applies the rule
// set, and persists non-duplicate suggestions plus an observability log row.
func (server *Server) evaluateUserPersonalization(ctx context.Context, userID int32) (PersonalizationEvalResult, error) {
	result := PersonalizationEvalResult{UserID: userID}

	plan, err := server.store.GetCurrentAIPlan(ctx, userID)
	if err != nil {
		if err == sql.ErrNoRows {
			result.Reason = "no_current_plan"
			return result, nil
		}
		return result, err
	}

	now := time.Now()
	windowStart := now.Add(-14 * 24 * time.Hour)
	weekStart := now.Add(-7 * 24 * time.Hour)

	metrics, err := server.store.ListUserBodyMetricsBetween(ctx, db.ListUserBodyMetricsBetweenParams{
		UserID:    userID,
		StartTime: windowStart,
		EndTime:   now,
	})
	if err != nil {
		return result, err
	}

	nutritionRows, err := server.store.SumLoggedNutritionByDay(ctx, db.SumLoggedNutritionByDayParams{
		UserID:    userID,
		StartDate: windowStart,
		EndDate:   now,
	})
	if err != nil {
		return result, err
	}

	completedSessions, err := server.store.CountCompletedWorkoutSessionsSince(ctx, db.CountCompletedWorkoutSessionsSinceParams{
		UserID: userID,
		Since:  sql.NullTime{Time: weekStart, Valid: true},
	})
	if err != nil {
		return result, err
	}

	weightSignal := ExtractWeightTrendSignal(metrics, now)
	nutritionSignal := ExtractNutritionAdherenceSignal(nutritionRows, plan.DailyTargetCalories)
	workoutSignal := ExtractWorkoutCompletionSignal(completedSessions, plan.SessionsPerWeek)

	goal := db.UserGoalGENERALFITNESS
	if plan.PrimaryGoal.Valid {
		goal = plan.PrimaryGoal.UserGoal
	}

	drafts := decidePersonalizationSuggestions(goal, plan.DailyTargetCalories, weightSignal, nutritionSignal, workoutSignal)

	for _, draft := range drafts {
		pending, err := server.store.CountPendingSuggestionsByType(ctx, db.CountPendingSuggestionsByTypeParams{
			UserID:         userID,
			SuggestionType: draft.Type,
		})
		if err != nil {
			return result, err
		}
		if pending > 0 {
			result.SkippedDuplicate++
			continue
		}

		payloadJSON, err := json.Marshal(draft.Payload)
		if err != nil {
			return result, err
		}

		if _, err := server.store.CreateSuggestion(ctx, db.CreateSuggestionParams{
			UserID:         userID,
			SuggestionType: draft.Type,
			Title:          draft.Title,
			Body:           draft.Body,
			Payload:        payloadJSON,
		}); err != nil {
			return result, err
		}
		result.Generated++
	}

	server.logPersonalizationEvaluation(ctx, userID, plan.ID, weightSignal, nutritionSignal, workoutSignal, drafts)

	return result, nil
}

// logPersonalizationEvaluation writes a daily_eval observability log capturing the
// signals and the suggestions emitted by this run. Logging failures are
// non-fatal and only logged to stderr.
func (server *Server) logPersonalizationEvaluation(
	ctx context.Context,
	userID int32,
	planID int32,
	weight WeightTrendSignal,
	nutrition NutritionAdherenceSignal,
	workout WorkoutCompletionSignal,
	drafts []suggestionDraft,
) {
	emitted := make([]map[string]any, 0, len(drafts))
	for _, d := range drafts {
		emitted = append(emitted, map[string]any{
			"type":  d.Type,
			"title": d.Title,
		})
	}

	decision := map[string]any{
		"signals": map[string]any{
			"weight_trend":        weight,
			"nutrition_adherence": nutrition,
			"workout_completion":  workout,
		},
		"emitted_suggestions": emitted,
	}

	decisionJSON, err := json.Marshal(decision)
	if err != nil {
		log.Printf("personalization eval log marshal failed for user %d: %v", userID, err)
		return
	}

	if _, err := server.store.CreatePersonalizationLog(ctx, db.CreatePersonalizationLogParams{
		UserID:       userID,
		PlanID:       sql.NullInt32{Int32: planID, Valid: true},
		TriggerType:  "daily_eval",
		DecisionData: decisionJSON,
	}); err != nil {
		log.Printf("personalization eval log insert failed for user %d: %v", userID, err)
	}
}
