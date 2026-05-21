package api

import (
	"math"
	"strings"
	"time"

	db "github.com/pepes0cool/simplicity/db/sqlc"
)

// NutritionTargets is the unified daily nutrition target for a user, shared by
// the AI plan, starter recommendation, and generated meal-plan flows.
type NutritionTargets struct {
	Calories int32   `json:"calories"`
	ProteinG float64 `json:"protein_g"`
	CarbsG   float64 `json:"carbs_g"`
	FatG     float64 `json:"fat_g"`
}

// CalculateNutritionTargets computes personalized daily targets using the
// Mifflin-St Jeor BMR, an activity multiplier, percentage-based goal
// adjustments (-15% for weight loss with gender-specific floors, +7% for muscle
// gain), and protein g/kg with a lean-mass cap for heavy users on a deficit.
//
// Defensive clamps mirror the historical behavior: age<=0 -> 28, height<140 ->
// 170, weight<45 -> 68.
func CalculateNutritionTargets(profile db.User, goal db.UserGoal) NutritionTargets {
	weight := normalizedWeightKg(profile.WeightKg)
	tdee := EstimateProfileTDEE(profile)

	calories := int32(math.Round(tdee))
	proteinPerKg := 2.0
	fatShare := 0.25

	switch goal {
	case db.UserGoalWEIGHTLOSS:
		calories = int32(math.Round(tdee * 0.85)) // Default -15%
		minCals := int32(1200)
		if isMaleProfile(profile) {
			minCals = 1500
		}
		if calories < minCals {
			calories = minCals
		} // Absolute safety floor
		proteinPerKg = 2.2
		fatShare = 0.28
	case db.UserGoalMUSCLEGAIN:
		calories = int32(math.Round(tdee * 1.07)) // Default +7%
		proteinPerKg = 2.0
		fatShare = 0.25
	default:
		proteinPerKg = 1.8
	}

	proteinG := weight * proteinPerKg
	// Simple lean-mass scaling for heavy users on a cut.
	if goal == db.UserGoalWEIGHTLOSS && weight > 90 {
		proteinG = 85 * proteinPerKg
	}

	fatG := (float64(calories) * fatShare) / 9
	carbsG := (float64(calories) - proteinG*4 - fatG*9) / 4

	return NutritionTargets{
		Calories: calories,
		ProteinG: round1(proteinG),
		CarbsG:   round1(carbsG),
		FatG:     round1(fatG),
	}
}

// EstimateProfileTDEE computes maintenance TDEE (Mifflin-St Jeor BMR scaled by
// the activity multiplier) without any goal-based calorie adjustment.
func EstimateProfileTDEE(profile db.User) float64 {
	age := calculateAge(profile.DateOfBirth, time.Now())
	if age <= 0 {
		age = 28
	}
	height := profile.HeightCm
	if height < 140 {
		height = 170
	}
	weight := normalizedWeightKg(profile.WeightKg)

	bmr := 10*weight + 6.25*height - 5*float64(age)
	switch strings.ToLower(strings.TrimSpace(profile.Gender)) {
	case "male":
		bmr += 5
	case "female":
		bmr -= 161
	default:
		bmr -= 78
	}

	return bmr * activityMultiplier(profile.ActiveType)
}

func normalizedWeightKg(weight float64) float64 {
	if weight < 45 {
		return 68
	}
	return weight
}

func isMaleProfile(profile db.User) bool {
	return strings.ToLower(strings.TrimSpace(profile.Gender)) == "male"
}
