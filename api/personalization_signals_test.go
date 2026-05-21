package api

import (
	"testing"
	"time"

	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func bodyMetric(weight float64, recordedAt time.Time) db.UserBodyMetric {
	return db.UserBodyMetric{WeightKg: weight, HeightCm: 175, RecordedAt: recordedAt}
}

func TestExtractWeightTrendSignal_Stalled(t *testing.T) {
	now := time.Now()
	metrics := []db.UserBodyMetric{
		bodyMetric(80.0, now.Add(-13*24*time.Hour)),
		bodyMetric(80.1, now.Add(-12*24*time.Hour)),
		bodyMetric(80.0, now.Add(-3*24*time.Hour)),
		bodyMetric(79.95, now.Add(-1*24*time.Hour)),
	}

	signal := ExtractWeightTrendSignal(metrics, now)

	require.True(t, signal.SufficientData)
	require.True(t, signal.IsStalled)
}

func TestExtractWeightTrendSignal_Trending(t *testing.T) {
	now := time.Now()
	metrics := []db.UserBodyMetric{
		bodyMetric(80.0, now.Add(-13*24*time.Hour)),
		bodyMetric(80.0, now.Add(-12*24*time.Hour)),
		bodyMetric(78.0, now.Add(-3*24*time.Hour)),
		bodyMetric(78.0, now.Add(-1*24*time.Hour)),
	}

	signal := ExtractWeightTrendSignal(metrics, now)

	require.True(t, signal.SufficientData)
	require.False(t, signal.IsStalled)
	require.InDelta(t, -2.5, signal.DeltaPct, 0.01)
}

func TestExtractWeightTrendSignal_InsufficientData(t *testing.T) {
	now := time.Now()
	metrics := []db.UserBodyMetric{
		bodyMetric(80.0, now.Add(-2*24*time.Hour)),
		bodyMetric(80.0, now.Add(-1*24*time.Hour)),
	}

	signal := ExtractWeightTrendSignal(metrics, now)

	require.False(t, signal.SufficientData)
}

func TestExtractWeightTrendSignal_RequiresBothWindows(t *testing.T) {
	now := time.Now()
	// All weigh-ins fall in the recent window only.
	metrics := []db.UserBodyMetric{
		bodyMetric(80.0, now.Add(-3*24*time.Hour)),
		bodyMetric(80.0, now.Add(-2*24*time.Hour)),
		bodyMetric(80.0, now.Add(-1*24*time.Hour)),
	}

	signal := ExtractWeightTrendSignal(metrics, now)

	require.False(t, signal.SufficientData)
}

func nutritionDay(cals float64) db.SumLoggedNutritionByDayRow {
	return db.SumLoggedNutritionByDayRow{TotalCalories: cals}
}

func TestExtractNutritionAdherenceSignal_HighAdherence(t *testing.T) {
	logs := []db.SumLoggedNutritionByDayRow{
		nutritionDay(2000), nutritionDay(1950), nutritionDay(2100), nutritionDay(1900),
	}

	signal := ExtractNutritionAdherenceSignal(logs, 2000)

	require.True(t, signal.SufficientData)
	require.InDelta(t, 1.0, signal.AdherenceScore, 0.001)
}

func TestExtractNutritionAdherenceSignal_LowAdherence(t *testing.T) {
	logs := []db.SumLoggedNutritionByDayRow{
		nutritionDay(3000), nutritionDay(1000), nutritionDay(3200), nutritionDay(900),
	}

	signal := ExtractNutritionAdherenceSignal(logs, 2000)

	require.True(t, signal.SufficientData)
	require.Less(t, signal.AdherenceScore, 0.5)
}

func TestExtractNutritionAdherenceSignal_InsufficientData(t *testing.T) {
	logs := []db.SumLoggedNutritionByDayRow{nutritionDay(2000), nutritionDay(2000), nutritionDay(2000)}

	signal := ExtractNutritionAdherenceSignal(logs, 2000)

	require.False(t, signal.SufficientData)
}

func TestExtractNutritionAdherenceSignal_NoTarget(t *testing.T) {
	logs := []db.SumLoggedNutritionByDayRow{
		nutritionDay(2000), nutritionDay(2000), nutritionDay(2000), nutritionDay(2000),
	}

	signal := ExtractNutritionAdherenceSignal(logs, 0)

	require.False(t, signal.SufficientData)
}

func TestExtractWorkoutCompletionSignal(t *testing.T) {
	signal := ExtractWorkoutCompletionSignal(1, 4)
	require.True(t, signal.SufficientData)
	require.InDelta(t, 0.25, signal.CompletionRatio, 0.001)

	capped := ExtractWorkoutCompletionSignal(6, 4)
	require.InDelta(t, 1.0, capped.CompletionRatio, 0.001)

	insufficient := ExtractWorkoutCompletionSignal(3, 0)
	require.False(t, insufficient.SufficientData)
}
