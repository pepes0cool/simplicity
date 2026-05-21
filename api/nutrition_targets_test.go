package api

import (
	"testing"
	"time"

	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestCalculateNutritionTargets_MaleMuscleGain(t *testing.T) {
	profile := db.User{
		Gender:      "male",
		DateOfBirth: time.Now().AddDate(-30, 0, 0),
		HeightCm:    180,
		WeightKg:    80,
		ActiveType:  db.ActiveTypeMODERATELYACTIVE,
	}

	targets := CalculateNutritionTargets(profile, db.UserGoalMUSCLEGAIN)

	require.InDelta(t, 3009, targets.Calories, 50)
	require.Positive(t, targets.ProteinG)
	require.Positive(t, targets.CarbsG)
	require.Positive(t, targets.FatG)
}

func TestCalculateNutritionTargets_FemaleWeightLossFloor(t *testing.T) {
	profile := db.User{
		WeightKg:    45,
		HeightCm:    145,
		Gender:      "female",
		DateOfBirth: time.Now().AddDate(-60, 0, 0),
		ActiveType:  db.ActiveTypeNOTVERYACTIVE,
	}

	targets := CalculateNutritionTargets(profile, db.UserGoalWEIGHTLOSS)

	require.Equal(t, int32(1200), targets.Calories)
}

func TestCalculateNutritionTargets_MaleWeightLossFloor(t *testing.T) {
	profile := db.User{
		WeightKg:    50,
		HeightCm:    155,
		Gender:      "male",
		DateOfBirth: time.Now().AddDate(-60, 0, 0),
		ActiveType:  db.ActiveTypeNOTVERYACTIVE,
	}

	targets := CalculateNutritionTargets(profile, db.UserGoalWEIGHTLOSS)

	require.Equal(t, int32(1500), targets.Calories)
}

func TestCalculateNutritionTargets_HeavyUserProteinCapOnCut(t *testing.T) {
	profile := db.User{
		WeightKg:    100,
		HeightCm:    185,
		Gender:      "male",
		DateOfBirth: time.Now().AddDate(-30, 0, 0),
		ActiveType:  db.ActiveTypeMODERATELYACTIVE,
	}

	targets := CalculateNutritionTargets(profile, db.UserGoalWEIGHTLOSS)

	// Heavy users on a deficit cap protein at 85kg * 2.2 g/kg.
	require.InDelta(t, 85.0*2.2, targets.ProteinG, 0.1)
}

func TestCalculateNutritionTargets_WeightLossFatShare(t *testing.T) {
	profile := db.User{
		WeightKg:    80,
		HeightCm:    180,
		Gender:      "male",
		DateOfBirth: time.Now().AddDate(-30, 0, 0),
		ActiveType:  db.ActiveTypeLIGHTLYACTIVE,
	}

	targets := CalculateNutritionTargets(profile, db.UserGoalWEIGHTLOSS)

	require.InDelta(t, float64(targets.Calories)*0.28/9.0, targets.FatG, 1.0)
}

func TestEstimateProfileTDEE_MatchesMaintenance(t *testing.T) {
	profile := db.User{
		WeightKg:    80,
		HeightCm:    180,
		Gender:      "male",
		DateOfBirth: time.Now().AddDate(-30, 0, 0),
		ActiveType:  db.ActiveTypeMODERATELYACTIVE,
	}

	age := calculateAge(profile.DateOfBirth, time.Now())
	expectedBMR := 10*80.0 + 6.25*180.0 - 5*float64(age) + 5
	expectedTDEE := expectedBMR * 1.55
	require.InDelta(t, expectedTDEE, EstimateProfileTDEE(profile), 1.0)
}
