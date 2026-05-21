package api

import (
	"math"
	"time"

	db "github.com/pepes0cool/simplicity/db/sqlc"
)

// WeightTrendSignal holds the weight trend analysis results.
type WeightTrendSignal struct {
	SufficientData    bool    `json:"sufficient_data"`
	RecentAvgWeightKg float64 `json:"recent_avg_weight_kg"`
	PriorAvgWeightKg  float64 `json:"prior_avg_weight_kg"`
	DeltaPct          float64 `json:"delta_pct"`
	IsStalled         bool    `json:"is_stalled"`
}

// NutritionAdherenceSignal holds the nutrition adherence score.
type NutritionAdherenceSignal struct {
	SufficientData bool    `json:"sufficient_data"`
	AdherenceScore float64 `json:"adherence_score"` // fraction [0.0, 1.0] of adherent days
	LoggedDays     int     `json:"logged_days"`
}

// WorkoutCompletionSignal holds the workout adherence metrics.
type WorkoutCompletionSignal struct {
	SufficientData  bool    `json:"sufficient_data"`
	CompletionRatio float64 `json:"completion_ratio"` // fraction [0.0, 1.0] of completed vs target
	SessionsTarget  int32   `json:"sessions_target"`
	SessionsDone    int32   `json:"sessions_done"`
}

// ExtractWeightTrendSignal calculates weight change over a 14-day window.
// It groups metrics into two 7-day windows:
// - Week 2 (days 0 to 7 ago, closest to now)
// - Week 1 (days 8 to 14 ago)
// Requires at least 3 weigh-ins total across the 14 days to be sufficient.
// IsStalled = true if the absolute percent change between weeks is < 0.5%.
func ExtractWeightTrendSignal(metrics []db.UserBodyMetric, now time.Time) WeightTrendSignal {
	if len(metrics) < 3 {
		return WeightTrendSignal{SufficientData: false}
	}

	cutoff14d := now.Add(-14 * 24 * time.Hour)
	midpoint := now.Add(-7 * 24 * time.Hour)

	var w1Sum, w2Sum float64
	var w1Count, w2Count int

	for _, m := range metrics {
		if m.RecordedAt.Before(cutoff14d) || m.RecordedAt.After(now) {
			continue
		}
		if m.RecordedAt.Before(midpoint) {
			w1Sum += m.WeightKg
			w1Count++
		} else {
			w2Sum += m.WeightKg
			w2Count++
		}
	}

	// We require at least 3 measurements total, and at least 1 in each sub-window to avoid division-by-zero or pure empty trends.
	if (w1Count + w2Count) < 3 || w1Count == 0 || w2Count == 0 {
		return WeightTrendSignal{SufficientData: false}
	}

	w1Avg := w1Sum / float64(w1Count)
	w2Avg := w2Sum / float64(w2Count)

	delta := w2Avg - w1Avg
	deltaPct := (delta / w1Avg) * 100.0

	// IsStalled: absolute percentage change is less than 0.5%
	isStalled := math.Abs(deltaPct) < 0.5

	return WeightTrendSignal{
		SufficientData:    true,
		RecentAvgWeightKg: math.Round(w2Avg*10.0) / 10.0,
		PriorAvgWeightKg:  math.Round(w1Avg*10.0) / 10.0,
		DeltaPct:          math.Round(deltaPct*100.0) / 100.0,
		IsStalled:         isStalled,
	}
}

// ExtractNutritionAdherenceSignal calculates nutrition adherence over a window.
// Adherence = fraction of logged days that are within ±15% of the daily calorie target.
// Requires at least 4 logged days in the log results to be sufficient.
func ExtractNutritionAdherenceSignal(logs []db.SumLoggedNutritionByDayRow, dailyTarget int32) NutritionAdherenceSignal {
	if len(logs) < 4 || dailyTarget <= 0 {
		return NutritionAdherenceSignal{SufficientData: false}
	}

	var adherentDays int
	targetVal := float64(dailyTarget)
	lowerBound := targetVal * 0.85
	upperBound := targetVal * 1.15

	for _, log := range logs {
		if log.TotalCalories >= lowerBound && log.TotalCalories <= upperBound {
			adherentDays++
		}
	}

	score := float64(adherentDays) / float64(len(logs))

	return NutritionAdherenceSignal{
		SufficientData: true,
		AdherenceScore: math.Round(score*100.0) / 100.0,
		LoggedDays:     len(logs),
	}
}

// ExtractWorkoutCompletionSignal calculates workout completion over a week window.
// It compares the number of completed sessions against the weekly target in the plan.
// Capped at 1.0.
func ExtractWorkoutCompletionSignal(completedCount int32, sessionsPerWeek int32) WorkoutCompletionSignal {
	if sessionsPerWeek <= 0 {
		return WorkoutCompletionSignal{SufficientData: false}
	}

	ratio := float64(completedCount) / float64(sessionsPerWeek)
	if ratio > 1.0 {
		ratio = 1.0
	}

	return WorkoutCompletionSignal{
		SufficientData:  true,
		CompletionRatio: math.Round(ratio*100.0) / 100.0,
		SessionsTarget:  sessionsPerWeek,
		SessionsDone:    completedCount,
	}
}
