package api

import (
	"context"
	"testing"
	"time"

	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestRuleBasedAIPlannerGeneratePlan(t *testing.T) {
	planner := NewRuleBasedAIPlanner(func() time.Time {
		return time.Date(2026, time.May, 6, 9, 0, 0, 0, time.UTC)
	})

	plan, err := planner.GeneratePlan(context.Background(), AIPlannerGenerateInput{
		Profile: db.User{
			ID:          7,
			Gender:      "male",
			DateOfBirth: time.Date(1994, time.January, 10, 0, 0, 0, 0, time.UTC),
			HeightCm:    178,
			WeightKg:    81,
			Goals:       []db.UserGoal{db.UserGoalMUSCLEGAIN},
			ActiveType:  db.ActiveTypeMODERATELYACTIVE,
		},
		Candidates: []aiPlannerWorkout{
			{ID: 11, Title: "Upper Strength", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategorySTRENGTH, DurationMin: 50, CaloriesBurned: 340, CreatedBy: 77, Published: true},
			{ID: 12, Title: "Conditioning Blast", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategoryHIIT, DurationMin: 35, CaloriesBurned: 300, CreatedBy: 77, Published: true},
			{ID: 13, Title: "Mobility Reset", Difficulty: db.DifficultyLevelBEGINNER, Category: db.WorkoutCategoryMOBILITY, DurationMin: 25, CaloriesBurned: 120, CreatedBy: 77, Published: true},
		},
		FoodCandidates: testPlannerFoodCandidates(),
		StartDate:      time.Date(2026, time.May, 6, 15, 0, 0, 0, time.UTC),
	})
	require.NoError(t, err)

	require.Equal(t, "7-Day Muscle Gain Plan", plan.Title)
	require.Equal(t, int32(4), plan.SessionsPerWeek)
	require.Len(t, plan.Days, 7)
	require.Equal(t, "2026-05-06", plan.StartDate.Format("2006-01-02"))
	require.Equal(t, "2026-05-12", plan.EndDate.Format("2006-01-02"))
	require.Greater(t, plan.DailyTargets.Calories, int32(0))

	workoutDays := 0
	for _, day := range plan.Days {
		require.Len(t, day.Meals, 4)
		for _, meal := range day.Meals {
			require.NotNil(t, meal.FoodID)
			require.NotNil(t, meal.FoodName)
		}
		if day.DayType == db.AiPlanDayTypeWORKOUT {
			workoutDays++
			require.Len(t, day.Workouts, 1)
			require.NotZero(t, day.Workouts[0].WorkoutID)
		} else {
			require.Empty(t, day.Workouts)
		}
	}
	require.Equal(t, int(plan.SessionsPerWeek), workoutDays)
}

func TestRuleBasedAIPlannerAdjustPlan(t *testing.T) {
	planner := NewRuleBasedAIPlanner(func() time.Time {
		return time.Date(2026, time.May, 6, 9, 0, 0, 0, time.UTC)
	})

	baseInput := AIPlannerGenerateInput{
		Profile: db.User{
			ID:          9,
			Gender:      "female",
			DateOfBirth: time.Date(1991, time.June, 15, 0, 0, 0, 0, time.UTC),
			HeightCm:    165,
			WeightKg:    63,
			Goals:       []db.UserGoal{db.UserGoalWEIGHTLOSS},
			ActiveType:  db.ActiveTypeLIGHTLYACTIVE,
		},
		Candidates: []aiPlannerWorkout{
			{ID: 21, Title: "Walk and Core", Difficulty: db.DifficultyLevelBEGINNER, Category: db.WorkoutCategoryCARDIO, DurationMin: 30, CaloriesBurned: 180, CreatedBy: 81, Published: true},
			{ID: 22, Title: "Starter HIIT", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategoryHIIT, DurationMin: 28, CaloriesBurned: 230, CreatedBy: 81, Published: true},
			{ID: 23, Title: "Stretch Flow", Difficulty: db.DifficultyLevelBEGINNER, Category: db.WorkoutCategoryMOBILITY, DurationMin: 20, CaloriesBurned: 90, CreatedBy: 81, Published: true},
		},
		FoodCandidates: testPlannerFoodCandidates(),
		StartDate:      time.Date(2026, time.May, 6, 0, 0, 0, 0, time.UTC),
	}

	adjusted, err := planner.AdjustPlan(context.Background(), AIPlannerAdjustInput{
		AIPlannerGenerateInput: baseInput,
		CurrentPlan: db.AiPlan{
			ID:              33,
			SessionsPerWeek: 3,
		},
		Adjustment: db.AiPlanAdjustmentTypeMORESESSIONS,
	})
	require.NoError(t, err)
	require.Equal(t, int32(4), adjusted.SessionsPerWeek)
	require.True(t, adjusted.AdjustmentType.Valid)
	require.Equal(t, db.AiPlanAdjustmentTypeMORESESSIONS, adjusted.AdjustmentType.AiPlanAdjustmentType)

	easier, err := planner.AdjustPlan(context.Background(), AIPlannerAdjustInput{
		AIPlannerGenerateInput: baseInput,
		CurrentPlan: db.AiPlan{
			ID:              34,
			SessionsPerWeek: 3,
		},
		Adjustment: db.AiPlanAdjustmentTypeEASIER,
	})
	require.NoError(t, err)
	require.Equal(t, int32(3), easier.SessionsPerWeek)
	require.Contains(t, easier.Title, "Easier")

	harder, err := planner.AdjustPlan(context.Background(), AIPlannerAdjustInput{
		AIPlannerGenerateInput: baseInput,
		CurrentPlan: db.AiPlan{
			ID:              35,
			SessionsPerWeek: 3,
		},
		Adjustment: db.AiPlanAdjustmentTypeHARDER,
	})
	require.NoError(t, err)
	require.True(t, harder.AdjustmentType.Valid)
	require.Equal(t, db.AiPlanAdjustmentTypeHARDER, harder.AdjustmentType.AiPlanAdjustmentType)

	fewer, err := planner.AdjustPlan(context.Background(), AIPlannerAdjustInput{
		AIPlannerGenerateInput: baseInput,
		CurrentPlan: db.AiPlan{
			ID:              36,
			SessionsPerWeek: 3,
		},
		Adjustment: db.AiPlanAdjustmentTypeFEWERSESSIONS,
	})
	require.NoError(t, err)
	require.Equal(t, int32(2), fewer.SessionsPerWeek)
	require.True(t, fewer.AdjustmentType.Valid)
	require.Equal(t, db.AiPlanAdjustmentTypeFEWERSESSIONS, fewer.AdjustmentType.AiPlanAdjustmentType)
}

func TestRuleBasedAIPlannerSkipsLowQualityWorkoutTitlesWhenBetterCandidatesExist(t *testing.T) {
	t.Parallel()

	planner := NewRuleBasedAIPlanner(func() time.Time {
		return time.Date(2026, time.May, 6, 9, 0, 0, 0, time.UTC)
	})

	plan, err := planner.GeneratePlan(context.Background(), AIPlannerGenerateInput{
		Profile: db.User{
			ID:          42,
			Gender:      "male",
			DateOfBirth: time.Date(1992, time.July, 5, 0, 0, 0, 0, time.UTC),
			HeightCm:    180,
			WeightKg:    79,
			Goals:       []db.UserGoal{db.UserGoalGENERALFITNESS},
			ActiveType:  db.ActiveTypeMODERATELYACTIVE,
		},
		Candidates: []aiPlannerWorkout{
			{ID: 1, Title: "Heheh", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategorySTRENGTH, DurationMin: 40, CaloriesBurned: 260, CreatedBy: 42},
			{ID: 2, Title: "tiki taka", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategoryCARDIO, DurationMin: 35, CaloriesBurned: 240, CreatedBy: 42},
			{ID: 3, Title: "Custom Workout", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategoryHIIT, DurationMin: 30, CaloriesBurned: 220, CreatedBy: 42},
			{ID: 10, Title: "Full Body Strength", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategorySTRENGTH, DurationMin: 45, CaloriesBurned: 320, CreatedBy: 9, Published: true},
			{ID: 11, Title: "Tempo Cardio", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategoryCARDIO, DurationMin: 38, CaloriesBurned: 290, CreatedBy: 9, Published: true},
			{ID: 12, Title: "Conditioning Circuit", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategoryHIIT, DurationMin: 34, CaloriesBurned: 300, CreatedBy: 9, Published: true},
			{ID: 13, Title: "Mobility Reset", Difficulty: db.DifficultyLevelBEGINNER, Category: db.WorkoutCategoryMOBILITY, DurationMin: 24, CaloriesBurned: 110, CreatedBy: 9, Published: true},
		},
		StartDate: time.Date(2026, time.May, 6, 0, 0, 0, 0, time.UTC),
	})
	require.NoError(t, err)

	for _, day := range plan.Days {
		for _, workout := range day.Workouts {
			require.False(t, isLowQualityWorkoutTitle(workout.Title))
		}
	}
}

func TestRuleBasedAIPlannerKeepsMacroOnlyMealsWhenNoFoodCandidatesExist(t *testing.T) {
	t.Parallel()

	planner := NewRuleBasedAIPlanner(func() time.Time {
		return time.Date(2026, time.May, 6, 9, 0, 0, 0, time.UTC)
	})

	plan, err := planner.GeneratePlan(context.Background(), AIPlannerGenerateInput{
		Profile: db.User{
			ID:          51,
			Gender:      "female",
			DateOfBirth: time.Date(1996, time.March, 2, 0, 0, 0, 0, time.UTC),
			HeightCm:    168,
			WeightKg:    62,
			Goals:       []db.UserGoal{db.UserGoalWEIGHTLOSS},
			ActiveType:  db.ActiveTypeLIGHTLYACTIVE,
		},
		Candidates: []aiPlannerWorkout{
			{ID: 31, Title: "Walk and Core", Difficulty: db.DifficultyLevelBEGINNER, Category: db.WorkoutCategoryCARDIO, DurationMin: 30, CaloriesBurned: 180, CreatedBy: 81, Published: true},
			{ID: 32, Title: "Starter HIIT", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategoryHIIT, DurationMin: 28, CaloriesBurned: 230, CreatedBy: 81, Published: true},
			{ID: 33, Title: "Stretch Flow", Difficulty: db.DifficultyLevelBEGINNER, Category: db.WorkoutCategoryMOBILITY, DurationMin: 20, CaloriesBurned: 90, CreatedBy: 81, Published: true},
		},
		StartDate: time.Date(2026, time.May, 6, 0, 0, 0, 0, time.UTC),
	})
	require.NoError(t, err)

	for _, day := range plan.Days {
		for _, meal := range day.Meals {
			require.Nil(t, meal.FoodID)
			require.Nil(t, meal.FoodName)
		}
	}
}

func TestBuildWorkoutNotesAvoidsDuplicateWorkoutWording(t *testing.T) {
	t.Parallel()

	notes := buildWorkoutNotes(db.UserGoalGENERALFITNESS, aiPlannerDayWorkout{
		Title:       "Custom workout",
		Category:    db.WorkoutCategorySTRENGTH,
		DurationMin: 30,
	}, 0)

	require.NotContains(t, notes, "workout workout")
}

func testPlannerFoodCandidates() map[db.MealTime][]aiPlannerFood {
	return map[db.MealTime][]aiPlannerFood{
		db.MealTimeBREAKFAST: {
			{ID: 101, Name: "Greek Yogurt Bowl", Calories: 520, ProteinG: 28, CarbsG: 58, FatG: 14, LookupScore: 920},
			{ID: 102, Name: "Oatmeal With Fruit", Calories: 470, ProteinG: 18, CarbsG: 66, FatG: 11, LookupScore: 900},
		},
		db.MealTimeLUNCH: {
			{ID: 201, Name: "Grilled Chicken Rice Bowl", Calories: 760, ProteinG: 43, CarbsG: 82, FatG: 18, LookupScore: 920},
			{ID: 202, Name: "Salmon Rice Bowl", Calories: 720, ProteinG: 39, CarbsG: 74, FatG: 24, LookupScore: 900},
		},
		db.MealTimeDINNER: {
			{ID: 301, Name: "Beef Stir Fry", Calories: 780, ProteinG: 45, CarbsG: 76, FatG: 22, LookupScore: 920},
			{ID: 302, Name: "Tofu Rice Bowl", Calories: 690, ProteinG: 32, CarbsG: 79, FatG: 19, LookupScore: 890},
		},
		db.MealTimeSNACK: {
			{ID: 401, Name: "Protein Yogurt", Calories: 240, ProteinG: 17, CarbsG: 24, FatG: 6, LookupScore: 920},
			{ID: 402, Name: "Apple With Nuts", Calories: 260, ProteinG: 6, CarbsG: 26, FatG: 14, LookupScore: 900},
		},
	}
}
