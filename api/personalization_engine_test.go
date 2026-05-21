package api

import (
	"testing"

	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestDecidePersonalizationSuggestions_WeightStall(t *testing.T) {
	weight := WeightTrendSignal{SufficientData: true, IsStalled: true, DeltaPct: 0.1}
	nutrition := NutritionAdherenceSignal{SufficientData: true, AdherenceScore: 0.9}
	workout := WorkoutCompletionSignal{SufficientData: true, CompletionRatio: 0.9}

	drafts := decidePersonalizationSuggestions(
		db.UserGoalWEIGHTLOSS,
		2000,
		weight,
		nutrition,
		workout,
	)

	require.Len(t, drafts, 1)
	require.Equal(t, suggestionTypeMacroAdjustment, drafts[0].Type)
	require.Equal(t, "Reduce daily calories to break the stall", drafts[0].Title)

	// Suggested calories = 2000 - 125 = 1875
	require.Equal(t, int32(1875), drafts[0].Payload["suggested_target"])
}

func TestDecidePersonalizationSuggestions_WeightStall_ImproveEnduranceGoalsSkipped(t *testing.T) {
	weight := WeightTrendSignal{SufficientData: true, IsStalled: true, DeltaPct: 0.1}
	nutrition := NutritionAdherenceSignal{SufficientData: true, AdherenceScore: 0.9}
	workout := WorkoutCompletionSignal{SufficientData: true, CompletionRatio: 0.9}

	drafts := decidePersonalizationSuggestions(
		db.UserGoalIMPROVEENDURANCE,
		2000,
		weight,
		nutrition,
		workout,
	)

	// Staleness logic only triggers for weight loss goals.
	require.Empty(t, drafts)
}

func TestDecidePersonalizationSuggestions_LowNutritionAdherence(t *testing.T) {
	weight := WeightTrendSignal{SufficientData: true, IsStalled: false}
	nutrition := NutritionAdherenceSignal{SufficientData: true, AdherenceScore: 0.4}
	workout := WorkoutCompletionSignal{SufficientData: true, CompletionRatio: 0.9}

	drafts := decidePersonalizationSuggestions(
		db.UserGoalWEIGHTLOSS,
		2000,
		weight,
		nutrition,
		workout,
	)

	require.Len(t, drafts, 1)
	require.Equal(t, suggestionTypeAdherenceCoaching, drafts[0].Type)
}

func TestDecidePersonalizationSuggestions_LowWorkoutCompletion(t *testing.T) {
	weight := WeightTrendSignal{SufficientData: true, IsStalled: false}
	nutrition := NutritionAdherenceSignal{SufficientData: true, AdherenceScore: 0.9}
	workout := WorkoutCompletionSignal{SufficientData: true, CompletionRatio: 0.5}

	drafts := decidePersonalizationSuggestions(
		db.UserGoalWEIGHTLOSS,
		2000,
		weight,
		nutrition,
		workout,
	)

	require.Len(t, drafts, 1)
	require.Equal(t, suggestionTypeWorkoutAdjustment, drafts[0].Type)
}

func TestDecidePersonalizationSuggestions_Multiple(t *testing.T) {
	// A user can stall, fail nutrition, and fail workouts concurrently.
	weight := WeightTrendSignal{SufficientData: true, IsStalled: true, DeltaPct: 0.2}
	nutrition := NutritionAdherenceSignal{SufficientData: true, AdherenceScore: 0.3} // Also triggers stall because weight stall rule only expects >=0.8! Wait, stall is only for HIGH adherence.
	// Let's set nutrition adherence low to check both low nutrition + low workout signals.
	workout := WorkoutCompletionSignal{SufficientData: true, CompletionRatio: 0.4}

	drafts := decidePersonalizationSuggestions(
		db.UserGoalWEIGHTLOSS,
		2000,
		weight,
		nutrition,
		workout,
	)

	// Since nutrition is 0.3, weight stall (high adherence >= 0.8) does NOT trigger.
	// But low nutrition + low workout DO trigger.
	require.Len(t, drafts, 2)
	types := map[string]bool{drafts[0].Type: true, drafts[1].Type: true}
	require.True(t, types[suggestionTypeAdherenceCoaching])
	require.True(t, types[suggestionTypeWorkoutAdjustment])
}
