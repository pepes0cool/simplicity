package api

import (
	"database/sql"
	"testing"

	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestCollectAnalyzePhotoLabelsPrefersDishNameAndDedupes(t *testing.T) {
	t.Parallel()

	dishName := "Pho"
	analysis := InferencePredictResponse{
		DishName: &dishName,
		Predictions: []InferencePrediction{
			{Label: "pho", Score: 0.92},
			{Label: "Fried Chicken", Score: 0.75},
		},
	}

	labels, scores := collectAnalyzePhotoLabels(analysis)
	require.Equal(t, []string{"Pho", "Fried Chicken"}, labels)
	require.Equal(t, 0.92, scores["pho"])
	require.Equal(t, 0.75, scores["fried chicken"])
}

func TestBuildSuggestedPortionUsesAICaloriesWhenAvailable(t *testing.T) {
	t.Parallel()

	aiCalories := 450.0
	food := db.Food{
		Calories: nullableFloat64(400),
	}

	multiplier, loggedCalories, reason := buildSuggestedPortion(&aiCalories, food)
	require.Equal(t, 1.25, multiplier)
	require.NotNil(t, loggedCalories)
	require.Equal(t, 500.0, *loggedCalories)
	require.Equal(t, "ai_calories_ratio", reason)
}

func TestBuildSuggestedPortionFallsBackToDefault(t *testing.T) {
	t.Parallel()

	food := db.Food{
		Calories: nullableFloat64(320),
	}

	multiplier, loggedCalories, reason := buildSuggestedPortion(nil, food)
	require.Equal(t, 1.0, multiplier)
	require.NotNil(t, loggedCalories)
	require.Equal(t, 320.0, *loggedCalories)
	require.Equal(t, "default_1x", reason)
}

func nullableFloat64(value float64) sql.NullFloat64 {
	return sql.NullFloat64{
		Float64: value,
		Valid:   true,
	}
}
