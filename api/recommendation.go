package api

import (
	"database/sql"
	"errors"
	"math"
	"net/http"
	"sort"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	token2 "github.com/pepes0cool/simplicity/token"
)

type StarterPlanRequest struct {
	DaysPerWeek *int32 `json:"days_per_week" binding:"omitempty,min=2,max=6"`
}

type starterPlanTargets struct {
	Calories int32 `json:"calories"`
	ProteinG int32 `json:"protein_g"`
	CarbsG   int32 `json:"carbs_g"`
	FatG     int32 `json:"fat_g"`
}

type foodCandidate struct {
	ID       int32
	Name     string
	Calories float64
	ProteinG float64
	CarbsG   float64
	FatG     float64
}

type exerciseCandidate struct {
	ID        string
	Name      string
	Level     string
	Category  string
	Equipment string
}

func (server *Server) GenerateStarterPlan(ctx *gin.Context) {
	var req StarterPlanRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	profile := payload.User
	targets := buildStarterTargets(profile)
	daysPerWeek := chooseTrainingDays(profile.ActiveType)
	if req.DaysPerWeek != nil {
		daysPerWeek = int(*req.DaysPerWeek)
	}
	difficulty := chooseStarterDifficulty(profile.ActiveType)

	exercises, err := server.recommendExerciseCandidates(ctx, difficulty, daysPerWeek)
	if err != nil {
		writeCatalogError(ctx, http.StatusServiceUnavailable, "RECOMMENDATION_EXERCISES_UNAVAILABLE", "Exercise recommendations are not available right now.", withRetryable(true))
		return
	}
	foods, err := server.recommendFoodCandidates(ctx)
	if err != nil {
		writeCatalogError(ctx, http.StatusServiceUnavailable, "RECOMMENDATION_FOODS_UNAVAILABLE", "Meal recommendations are not available right now.", withRetryable(true))
		return
	}

	workoutArg := buildStarterWorkout(profile, targets, difficulty, exercises)
	mealArg := buildStarterMealPlan(profile, targets, foods)

	workout, err := server.store.CreateWorkoutTx(ctx, workoutArg)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "RECOMMENDATION_WORKOUT_CREATE_FAILED", "Unable to create your starter workout right now.", withRetryable(true))
		return
	}
	mealPlan, err := server.store.CreateMealPlanTx(ctx, mealArg)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "RECOMMENDATION_MEAL_PLAN_CREATE_FAILED", "Unable to create your starter meal plan right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "Starter workout and meal plan created.",
		Data: map[string]interface{}{
			"workout_id":     workout.ID,
			"meal_plan_id":   mealPlan.MealPlan.ID,
			"workout_path":   "/workouts/" + int32String(workout.ID),
			"meal_plan_path": "/meal-plans/" + int32String(mealPlan.MealPlan.ID),
			"targets":        targets,
			"rationale":      starterRationale(profile, daysPerWeek, difficulty),
		},
	})
}

func buildStarterTargets(profile token2.UserPayload) starterPlanTargets {
	weightKg := math.Max(profile.WeightKg, 45)
	heightCm := math.Max(profile.HeightCm, 140)
	age := ageYears(profile.DateOfBirth)
	if age <= 0 {
		age = 28
	}

	sexOffset := -161.0
	if strings.EqualFold(profile.Gender, "male") {
		sexOffset = 5
	}
	bmr := 10*weightKg + 6.25*heightCm - 5*float64(age) + sexOffset
	tdee := bmr * activeMultiplier(profile.ActiveType)
	calories := tdee + goalCalorieAdjustment(profile.Goals)
	if calories < 1400 {
		calories = 1400
	}

	proteinG := weightKg * proteinPerKg(profile.Goals)
	fatG := math.Max(weightKg*0.7, calories*0.22/9)
	carbsG := math.Max((calories-proteinG*4-fatG*9)/4, 80)

	return starterPlanTargets{
		Calories: int32(math.Round(calories/25) * 25),
		ProteinG: int32(math.Round(proteinG)),
		CarbsG:   int32(math.Round(carbsG)),
		FatG:     int32(math.Round(fatG)),
	}
}

func (server *Server) recommendExerciseCandidates(ctx *gin.Context, difficulty string, daysPerWeek int) ([]exerciseCandidate, error) {
	limit := 32
	if daysPerWeek >= 5 {
		limit = 48
	}
	var raw []map[string]interface{}
	if server.meili != nil && strings.TrimSpace(server.meili.apiKey) != "" {
		result, err := server.meili.SearchExercises(ctx, "", "strength", limit, 0)
		if err == nil {
			raw = result.Hits
		}
	}
	candidates := make([]exerciseCandidate, 0, limit)
	for _, hit := range raw {
		candidate := exerciseCandidate{
			ID:        strings.TrimSpace(meiliString(hit["id"])),
			Name:      strings.TrimSpace(meiliString(hit["name"])),
			Level:     strings.ToUpper(strings.TrimSpace(meiliString(hit["level"]))),
			Category:  strings.TrimSpace(meiliString(hit["category"])),
			Equipment: strings.TrimSpace(meiliString(hit["equipment"])),
		}
		if candidate.ID != "" && candidate.Name != "" {
			candidates = append(candidates, candidate)
		}
	}
	if len(candidates) < 6 {
		dbRows, err := server.searchExercisesWithDB(ctx, "", "strength", "", difficulty, "", limit, 0)
		if err == nil {
			for _, row := range dbRows {
				candidates = append(candidates, exerciseCandidateFromDB(row))
			}
		}
	}
	candidates = uniqueExerciseCandidates(candidates)
	if len(candidates) < 4 {
		return nil, errors.New("not enough exercise candidates")
	}
	return candidates, nil
}

func (server *Server) recommendFoodCandidates(ctx *gin.Context) ([]foodCandidate, error) {
	if server.meili == nil || strings.TrimSpace(server.meili.apiKey) == "" {
		return nil, errors.New("meili food index is not configured")
	}
	result, err := server.meili.SearchFoods(ctx, "", "", 80, 0)
	if err != nil {
		return nil, err
	}
	candidates := make([]foodCandidate, 0, len(result.Hits))
	for _, hit := range result.Hits {
		candidate := foodCandidate{
			ID:       int32(meiliIntValue(hit["id"])),
			Name:     strings.TrimSpace(meiliString(hit["name"])),
			Calories: derefFloat(meiliFloatPointer(hit["calories"])),
			ProteinG: derefFloat(meiliFloatPointer(hit["protein_g"])),
			CarbsG:   derefFloat(meiliFloatPointer(hit["carbs_g"])),
			FatG:     derefFloat(meiliFloatPointer(hit["fat_g"])),
		}
		if candidate.ID > 0 && candidate.Name != "" && candidate.Calories > 0 {
			candidates = append(candidates, candidate)
		}
	}
	if len(candidates) < 4 {
		return nil, errors.New("not enough food candidates")
	}
	return candidates, nil
}

func buildStarterWorkout(profile token2.UserPayload, targets starterPlanTargets, difficulty string, exercises []exerciseCandidate) db.CreateWorkoutRequest {
	selected := selectWorkoutExercises(exercises, 6)
	inputs := make([]db.ExerciseInput, 0, len(selected))
	for i, exercise := range selected {
		inputs = append(inputs, db.ExerciseInput{
			ExerciseID:  exercise.ID,
			OrderNo:     int32(i + 1),
			Sets:        3,
			Reps:        10,
			MinReps:     8,
			MaxReps:     12,
			RestSeconds: restSecondsForDifficulty(difficulty),
			Tempo:       "2-0-2",
			Unilateral:  false,
		})
	}
	return db.CreateWorkoutRequest{
		Title:          "Personal Starter Strength Workout",
		Description:    "A deterministic starter workout generated from your body metrics, goal, and activity level.",
		Difficulty:     difficulty,
		Category:       string(db.WorkoutCategorySTRENGTH),
		DurationMin:    int32(45 + len(inputs)*2),
		CaloriesBurned: int32(math.Max(float64(targets.Calories)*0.12, 180)),
		CreatedBy:      profile.ID,
		CreatedFor:     sql.NullInt32{Int32: profile.ID, Valid: true},
		Published:      false,
		Exercises:      inputs,
		ImageUrl:       "",
	}
}

func buildStarterMealPlan(profile token2.UserPayload, targets starterPlanTargets, foods []foodCandidate) db.CreateMealPlanTxParams {
	selected := selectMealFoods(foods)
	mealTargets := []struct {
		time  db.MealTime
		share float64
	}{
		{db.MealTimeBREAKFAST, 0.25},
		{db.MealTimeLUNCH, 0.35},
		{db.MealTimeDINNER, 0.30},
		{db.MealTimeSNACK, 0.10},
	}
	items := make([]db.CreateMealPlanItemParams, 0, len(mealTargets))
	for i, meal := range mealTargets {
		food := selected[i%len(selected)]
		targetCalories := float64(targets.Calories) * meal.share
		multiplier := 1.0
		if food.Calories > 0 {
			multiplier = math.Max(0.5, math.Min(2.5, targetCalories/food.Calories))
		}
		items = append(items, db.CreateMealPlanItemParams{
			FoodID:             sql.NullInt32{Int32: food.ID, Valid: true},
			DayNumber:          sql.NullInt32{Int32: 1, Valid: true},
			MealTime:           meal.time,
			QuantityMultiplier: sql.NullFloat64{Float64: roundTo(multiplier, 0.05), Valid: true},
			OrderNo:            int32(i + 1),
		})
	}
	return db.CreateMealPlanTxParams{
		Title:       "Personal Starter Meal Plan",
		Description: sql.NullString{String: "A deterministic one-day meal plan generated from your calorie and macro targets.", Valid: true},
		CreatorID:   profile.ID,
		CreatedFor:  sql.NullInt32{Int32: profile.ID, Valid: true},
		IsPublic:    sql.NullBool{Bool: false, Valid: true},
		DietTags:    []db.DietType{db.DietTypeNONE},
		ImageURL:    sql.NullString{String: "", Valid: false},
		Source:      db.MealPlanSourceMANUAL,
		Items:       items,
	}
}

func selectWorkoutExercises(exercises []exerciseCandidate, count int) []exerciseCandidate {
	selected := make([]exerciseCandidate, 0, count)
	used := map[string]bool{}
	preferred := []string{"squat", "press", "row", "lunge", "curl", "plank", "deadlift", "push", "pull"}
	for _, token := range preferred {
		for _, exercise := range exercises {
			if used[exercise.ID] {
				continue
			}
			if strings.Contains(strings.ToLower(exercise.Name), token) {
				selected = append(selected, exercise)
				used[exercise.ID] = true
				break
			}
		}
		if len(selected) >= count {
			return selected
		}
	}
	for _, exercise := range exercises {
		if used[exercise.ID] {
			continue
		}
		selected = append(selected, exercise)
		used[exercise.ID] = true
		if len(selected) >= count {
			return selected
		}
	}
	return selected
}

func selectMealFoods(foods []foodCandidate) []foodCandidate {
	sort.SliceStable(foods, func(i, j int) bool {
		return foods[i].ProteinG > foods[j].ProteinG
	})
	if len(foods) > 4 {
		return foods[:4]
	}
	return foods
}

func uniqueExerciseCandidates(items []exerciseCandidate) []exerciseCandidate {
	out := make([]exerciseCandidate, 0, len(items))
	seen := map[string]bool{}
	for _, item := range items {
		if item.ID == "" || seen[item.ID] {
			continue
		}
		seen[item.ID] = true
		out = append(out, item)
	}
	return out
}

func exerciseCandidateFromDB(row db.ListExercisesRow) exerciseCandidate {
	candidate := exerciseCandidate{ID: row.ID, Name: row.Name}
	if row.Level.Valid {
		candidate.Level = string(row.Level.ExperienceLevel)
	}
	if row.Category.Valid {
		candidate.Category = string(row.Category.ExerciseCategoryDetail)
	}
	if row.Equipment.Valid {
		candidate.Equipment = string(row.Equipment.ExerciseEquipment)
	}
	return candidate
}

func starterRationale(profile token2.UserPayload, daysPerWeek int, difficulty string) string {
	goal := "general fitness"
	if len(profile.Goals) > 0 {
		goal = strings.ToLower(strings.ReplaceAll(string(profile.Goals[0]), "_", " "))
	}
	return "Built for " + goal + " with " + strings.ToLower(string(profile.ActiveType)) + " activity, " + int32String(int32(daysPerWeek)) + " training days per week, and " + strings.ToLower(difficulty) + " exercise selection."
}

func activeMultiplier(activeType db.ActiveType) float64 {
	switch activeType {
	case db.ActiveTypeNOTVERYACTIVE:
		return 1.2
	case db.ActiveTypeLIGHTLYACTIVE:
		return 1.375
	case db.ActiveTypeMODERATELYACTIVE:
		return 1.55
	case db.ActiveTypeVERYACTIVE:
		return 1.725
	default:
		return 1.375
	}
}

func chooseTrainingDays(activeType db.ActiveType) int {
	switch activeType {
	case db.ActiveTypeNOTVERYACTIVE:
		return 2
	case db.ActiveTypeLIGHTLYACTIVE:
		return 3
	case db.ActiveTypeMODERATELYACTIVE:
		return 4
	case db.ActiveTypeVERYACTIVE:
		return 5
	default:
		return 3
	}
}

func chooseStarterDifficulty(activeType db.ActiveType) string {
	switch activeType {
	case db.ActiveTypeVERYACTIVE:
		return string(db.DifficultyLevelINTERMEDIATE)
	default:
		return string(db.DifficultyLevelBEGINNER)
	}
}

func goalCalorieAdjustment(goals []db.UserGoal) float64 {
	for _, goal := range goals {
		switch goal {
		case db.UserGoalWEIGHTLOSS:
			return -350
		case db.UserGoalMUSCLEGAIN:
			return 250
		}
	}
	return 0
}

func proteinPerKg(goals []db.UserGoal) float64 {
	for _, goal := range goals {
		if goal == db.UserGoalMUSCLEGAIN {
			return 1.9
		}
	}
	return 1.6
}

func restSecondsForDifficulty(difficulty string) int32 {
	if difficulty == string(db.DifficultyLevelINTERMEDIATE) {
		return 75
	}
	return 60
}

func ageYears(dateOfBirth time.Time) int {
	if dateOfBirth.IsZero() {
		return 0
	}
	now := time.Now()
	age := now.Year() - dateOfBirth.Year()
	if now.YearDay() < dateOfBirth.YearDay() {
		age--
	}
	return age
}

func derefFloat(value *float64) float64 {
	if value == nil {
		return 0
	}
	return *value
}

func roundTo(value, step float64) float64 {
	if step <= 0 {
		return value
	}
	return math.Round(value/step) * step
}

func int32String(value int32) string {
	if value == 0 {
		return "0"
	}
	negative := value < 0
	if negative {
		value = -value
	}
	digits := make([]byte, 0, 11)
	for value > 0 {
		digits = append(digits, byte('0'+value%10))
		value /= 10
	}
	if negative {
		digits = append(digits, '-')
	}
	for i, j := 0, len(digits)-1; i < j; i, j = i+1, j-1 {
		digits[i], digits[j] = digits[j], digits[i]
	}
	return string(digits)
}
