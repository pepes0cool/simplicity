package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	mockdb "github.com/pepes0cool/simplicity/db/mock"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
	"go.uber.org/mock/gomock"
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

func expectCreateInitialPlanPersonalizationLog(t *testing.T, store *mockdb.MockStore, userID, planID int32) {
	expectCreatePersonalizationLog(t, store, userID, planID, "initial_plan")
}

func expectCreateManualRefreshPersonalizationLog(t *testing.T, store *mockdb.MockStore, userID, planID int32) {
	expectCreatePersonalizationLog(t, store, userID, planID, "manual_refresh")
}

func expectCreatePersonalizationLog(t *testing.T, store *mockdb.MockStore, userID, planID int32, triggerType string) {
	store.EXPECT().CreatePersonalizationLog(gomock.Any(), gomock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.CreatePersonalizationLogParams) (db.PersonalizationLog, error) {
			require.Equal(t, userID, arg.UserID)
			require.True(t, arg.PlanID.Valid)
			require.Equal(t, planID, arg.PlanID.Int32)
			require.Equal(t, triggerType, arg.TriggerType)
			require.True(t, json.Valid(arg.DecisionData))

			// Decode the stored payload and assert concrete shape so empty
			// input context, missing rules, or dropped suggestions would fail.
			var decoded PersonalizationLogData
			require.NoError(t, json.Unmarshal(arg.DecisionData, &decoded))

			// input_context must always be present as an object.
			require.Contains(t, string(arg.DecisionData), "\"input_context\"")

			// A baseline rule evaluation must be recorded.
			require.NotEmpty(t, decoded.RuleEvaluations)
			require.Equal(t, "goal_based_target_generation", decoded.RuleEvaluations[0].RuleName)
			require.Equal(t, "applied", decoded.RuleEvaluations[0].Status)
			require.NotEmpty(t, decoded.RuleEvaluations[0].Evidence)
			require.NotEmpty(t, decoded.RuleEvaluations[0].Recommendation)

			// Exactly one typed AI-plan output suggestion must be present.
			require.Len(t, decoded.OutputSuggestions, 1)
			require.Equal(t, "ai_plan", decoded.OutputSuggestions[0].Type)
			require.GreaterOrEqual(t, decoded.OutputSuggestions[0].PlannedDayCount, 1)
			if triggerType == "manual_refresh" {
				require.NotEmpty(t, decoded.OutputSuggestions[0].AdjustmentApplied)
			} else {
				require.Empty(t, decoded.OutputSuggestions[0].AdjustmentApplied)
			}

			return db.PersonalizationLog{ID: 1, UserID: arg.UserID, PlanID: arg.PlanID, TriggerType: arg.TriggerType, DecisionData: arg.DecisionData}, nil
		},
	)
}

func stubAIPlanGenerationAccess(
	store *mockdb.MockStore,
	activeSubscriptions []db.ListActiveSubscriptionEntitlementsForUserRow,
	featureGrants []db.FeatureEntitlementGrant,
	featureCredits []db.FeatureCreditGrant,
) {
	store.EXPECT().
		ListActiveSubscriptionEntitlementsForUser(gomock.Any(), gomock.Any()).
		Return(activeSubscriptions, nil).
		AnyTimes()
	store.EXPECT().
		ListActiveFeatureEntitlementGrantsForUser(gomock.Any(), gomock.Any()).
		Return(featureGrants, nil).
		AnyTimes()
	store.EXPECT().
		ListActiveFeatureCreditGrantsForUser(gomock.Any(), gomock.Any()).
		Return(featureCredits, nil).
		AnyTimes()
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

func TestMergeAIPlanFoodCandidatesDeduplicatesByNormalizedName(t *testing.T) {
	t.Parallel()

	got := mergeAIPlanFoodCandidates(
		[]aiPlannerFood{
			{ID: 1, Name: "Pho Bo", Calories: 500, ProteinG: 30, CarbsG: 60, FatG: 10, LookupScore: 10},
			{ID: 2, Name: "Chicken Rice", Calories: 600, ProteinG: 35, CarbsG: 70, FatG: 12, LookupScore: 20},
		},
		[]aiPlannerFood{
			{ID: 3, Name: "Pho-Bo", Calories: 520, ProteinG: 32, CarbsG: 62, FatG: 11, LookupScore: 30},
			{ID: 4, Name: "Chicken Rice", Calories: 610, ProteinG: 35, CarbsG: 71, FatG: 12, LookupScore: 20},
			{ID: 5, Name: "Tofu Bowl", Calories: 450, ProteinG: 24, CarbsG: 50, FatG: 9, LookupScore: 15},
		},
	)

	require.Len(t, got, 3)
	require.Equal(t, int32(3), got[0].ID)
	require.Equal(t, "Pho-Bo", got[0].Name)
	require.Equal(t, int32(2), got[1].ID)
	require.Equal(t, int32(5), got[2].ID)
}

func TestRuleBasedAIPlannerAvoidsRepeatingSameFoodNameAcrossRecentDays(t *testing.T) {
	t.Parallel()

	planner := NewRuleBasedAIPlanner(func() time.Time {
		return time.Date(2026, time.May, 6, 9, 0, 0, 0, time.UTC)
	})

	mealCandidates := map[db.MealTime][]aiPlannerFood{}
	for _, mealTime := range []db.MealTime{db.MealTimeBREAKFAST, db.MealTimeLUNCH, db.MealTimeDINNER, db.MealTimeSNACK} {
		mealCandidates[mealTime] = []aiPlannerFood{
			{ID: 1000 + int32(len(mealCandidates))*10 + 1, Name: "Pho Bo", Calories: 520, ProteinG: 32, CarbsG: 58, FatG: 12, LookupScore: 1000},
			{ID: 1000 + int32(len(mealCandidates))*10 + 2, Name: "Pho-Bo", Calories: 525, ProteinG: 31, CarbsG: 59, FatG: 12, LookupScore: 990},
			{ID: 1000 + int32(len(mealCandidates))*10 + 3, Name: "Chicken Rice", Calories: 540, ProteinG: 35, CarbsG: 62, FatG: 11, LookupScore: 930},
			{ID: 1000 + int32(len(mealCandidates))*10 + 4, Name: "Salmon Bowl", Calories: 530, ProteinG: 34, CarbsG: 55, FatG: 14, LookupScore: 920},
			{ID: 1000 + int32(len(mealCandidates))*10 + 5, Name: "Tofu Bowl", Calories: 500, ProteinG: 28, CarbsG: 54, FatG: 10, LookupScore: 910},
		}
	}

	plan, err := planner.GeneratePlan(context.Background(), AIPlannerGenerateInput{
		Profile: db.User{
			ID:          61,
			Gender:      "male",
			DateOfBirth: time.Date(1993, time.January, 1, 0, 0, 0, 0, time.UTC),
			HeightCm:    175,
			WeightKg:    75,
			Goals:       []db.UserGoal{db.UserGoalGENERALFITNESS},
			ActiveType:  db.ActiveTypeMODERATELYACTIVE,
		},
		Candidates: []aiPlannerWorkout{
			{ID: 1, Title: "Strength Builder", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategorySTRENGTH, DurationMin: 40, CaloriesBurned: 250, Published: true},
			{ID: 2, Title: "Cardio Builder", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategoryCARDIO, DurationMin: 35, CaloriesBurned: 260, Published: true},
			{ID: 3, Title: "Mobility Builder", Difficulty: db.DifficultyLevelBEGINNER, Category: db.WorkoutCategoryMOBILITY, DurationMin: 25, CaloriesBurned: 120, Published: true},
		},
		FoodCandidates: mealCandidates,
		StartDate:      time.Date(2026, time.May, 6, 0, 0, 0, 0, time.UTC),
	})
	require.NoError(t, err)

	for _, mealTime := range []db.MealTime{db.MealTimeBREAKFAST, db.MealTimeLUNCH, db.MealTimeDINNER, db.MealTimeSNACK} {
		consecutiveRecentPho := 0
		for _, day := range plan.Days {
			for _, meal := range day.Meals {
				if meal.MealTime != mealTime || meal.FoodName == nil {
					continue
				}
				if normalizedPlannerFoodName(*meal.FoodName) == "pho bo" {
					consecutiveRecentPho++
				} else {
					consecutiveRecentPho = 0
				}
				require.LessOrEqual(t, consecutiveRecentPho, 2)
			}
		}
	}
}

func TestRuleBasedAIPlannerRotatesWorkoutCategoriesWhenAlternativesExist(t *testing.T) {
	t.Parallel()

	planner := NewRuleBasedAIPlanner(func() time.Time {
		return time.Date(2026, time.May, 6, 9, 0, 0, 0, time.UTC)
	})

	plan, err := planner.GeneratePlan(context.Background(), AIPlannerGenerateInput{
		Profile: db.User{
			ID:          62,
			Gender:      "female",
			DateOfBirth: time.Date(1995, time.January, 1, 0, 0, 0, 0, time.UTC),
			HeightCm:    165,
			WeightKg:    62,
			Goals:       []db.UserGoal{db.UserGoalWEIGHTLOSS},
			ActiveType:  db.ActiveTypeVERYACTIVE,
		},
		Candidates: []aiPlannerWorkout{
			{ID: 10, Title: "HIIT Pushup Circuit", Description: "pushup bodyweight intervals", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategoryHIIT, DurationMin: 30, CaloriesBurned: 300, Published: true},
			{ID: 11, Title: "Cardio Intervals", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategoryCARDIO, DurationMin: 35, CaloriesBurned: 320, Published: true},
			{ID: 12, Title: "Strength Squat Session", Description: "squat strength basics", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategorySTRENGTH, DurationMin: 40, CaloriesBurned: 260, Published: true},
			{ID: 13, Title: "Mobility Reset", Difficulty: db.DifficultyLevelBEGINNER, Category: db.WorkoutCategoryMOBILITY, DurationMin: 25, CaloriesBurned: 120, Published: true},
			{ID: 14, Title: "Tempo Cardio", Difficulty: db.DifficultyLevelINTERMEDIATE, Category: db.WorkoutCategoryCARDIO, DurationMin: 32, CaloriesBurned: 280, Published: true},
		},
		StartDate: time.Date(2026, time.May, 6, 0, 0, 0, 0, time.UTC),
	})
	require.NoError(t, err)

	categories := map[db.WorkoutCategory]struct{}{}
	var previous *db.WorkoutCategory
	immediateRepeats := 0
	workoutDays := 0
	for _, day := range plan.Days {
		if day.DayType != db.AiPlanDayTypeWORKOUT {
			continue
		}
		require.Len(t, day.Workouts, 1)
		category := day.Workouts[0].Category
		categories[category] = struct{}{}
		if previous != nil && *previous == category {
			immediateRepeats++
		}
		previous = &category
		workoutDays++
	}

	require.Equal(t, int(plan.SessionsPerWeek), workoutDays)
	require.GreaterOrEqual(t, len(categories), 3)
	require.LessOrEqual(t, immediateRepeats, 1)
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
func TestCalculateDailyTargets(t *testing.T) {
	testCases := []struct {
		name     string
		profile  db.User
		goal     db.UserGoal
		expected int32
	}{
		{
			name: "Male Muscle Gain",
			profile: db.User{
				Gender:      "male",
				DateOfBirth: time.Now().AddDate(-30, 0, 0),
				HeightCm:    180,
				WeightKg:    80,
				ActiveType:  db.ActiveTypeMODERATELYACTIVE,
			},
			goal:     db.UserGoalMUSCLEGAIN,
			expected: 3009, // Calculated value
		},
		{
			name: "Female Weight Loss",
			profile: db.User{
				Gender:      "female",
				DateOfBirth: time.Now().AddDate(-25, 0, 0),
				HeightCm:    165,
				WeightKg:    65,
				ActiveType:  db.ActiveTypeLIGHTLYACTIVE,
			},
			goal:     db.UserGoalWEIGHTLOSS,
			expected: 1631, // TDEE * 0.85 with percentage-based scaling
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			targets := calculateDailyTargets(tc.profile, tc.goal)
			require.InDelta(t, tc.expected, targets.Calories, 50)
			require.Positive(t, targets.ProteinG)
			require.Positive(t, targets.CarbsG)
			require.Positive(t, targets.FatG)
		})
	}
}

func TestCalculateDailyTargets_PercentageScaling(t *testing.T) {
	profile := db.User{WeightKg: 80, HeightCm: 180, Gender: "male", DateOfBirth: time.Now().AddDate(-30, 0, 0), ActiveType: db.ActiveTypeLIGHTLYACTIVE}

	// Muscle Gain should be +5-10% (e.g. TDEE * 1.07)
	targetsBulk := calculateDailyTargets(profile, db.UserGoalMUSCLEGAIN)

	// Weight Loss should be -10-20% (e.g. TDEE * 0.85)
	targetsCut := calculateDailyTargets(profile, db.UserGoalWEIGHTLOSS)

	// Fat should be 20-25% for muscle gain, 25-30% for weight loss
	require.Greater(t, targetsBulk.Calories, targetsCut.Calories)
	require.InDelta(t, float64(targetsBulk.Calories)*0.25/9.0, float64(targetsBulk.FatG), 1.0)
	require.InDelta(t, float64(targetsCut.Calories)*0.28/9.0, float64(targetsCut.FatG), 1.0)
}

func TestCalculateDailyTargets_SafetyFloors(t *testing.T) {
	// Profiles are intentionally small/old so that the pre-clamp cut
	// calories (TDEE * 0.85) land BELOW the safety floor. This exercises
	// the floor enforcement branch rather than vacuously passing because
	// the natural calorie target was already above the floor.
	//
	// calculateDailyTargets clamps weight<45 -> 68 and height<140 -> 170,
	// so we stay just above those thresholds and lean on age + low
	// activity to drop TDEE.
	//
	// Female (45kg, 145cm, age 60, NOTVERYACTIVE -> 1.2x):
	//   BMR  = 10*45 + 6.25*145 - 5*60 - 161 = 895.25
	//   TDEE = 895.25 * 1.2     = 1074.3
	//   Cut  = 1074.3 * 0.85    = 913.155  -> < 1200 floor
	profileF := db.User{
		WeightKg:    45,
		HeightCm:    145,
		Gender:      "female",
		DateOfBirth: time.Now().AddDate(-60, 0, 0),
		ActiveType:  db.ActiveTypeNOTVERYACTIVE,
	}
	targetsF := calculateDailyTargets(profileF, db.UserGoalWEIGHTLOSS)
	require.Equal(t, int32(1200), targetsF.Calories, "female cut calories should be clamped up to the 1200 floor")

	// Male (50kg, 155cm, age 60, NOTVERYACTIVE -> 1.2x):
	//   BMR  = 10*50 + 6.25*155 - 5*60 + 5 = 1173.75
	//   TDEE = 1173.75 * 1.2    = 1408.5
	//   Cut  = 1408.5 * 0.85    = 1197.225 -> < 1500 floor
	profileM := db.User{
		WeightKg:    50,
		HeightCm:    155,
		Gender:      "male",
		DateOfBirth: time.Now().AddDate(-60, 0, 0),
		ActiveType:  db.ActiveTypeNOTVERYACTIVE,
	}
	targetsM := calculateDailyTargets(profileM, db.UserGoalWEIGHTLOSS)
	require.Equal(t, int32(1500), targetsM.Calories, "male cut calories should be clamped up to the 1500 floor")
}

func TestValidatePlanWorkoutIDs(t *testing.T) {
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	server := &Server{store: store}

	days := []aiPlannerDay{
		{
			Workouts: []aiPlannerDayWorkout{
				{WorkoutID: 1},
			},
		},
	}

	store.EXPECT().
		GetAIPlanWorkoutsByIDs(gomock.Any(), gomock.Any()).
		Times(1).
		Return([]db.GetAIPlanWorkoutsByIDsRow{{ID: 1}}, nil)

	err := server.validatePlanWorkoutIDs(context.Background(), 1, days)
	require.NoError(t, err)

	// Test invalid IDs
	store.EXPECT().
		GetAIPlanWorkoutsByIDs(gomock.Any(), gomock.Any()).
		Times(1).
		Return([]db.GetAIPlanWorkoutsByIDsRow{}, nil)

	err = server.validatePlanWorkoutIDs(context.Background(), 1, days)
	require.ErrorIs(t, err, errAIPlanInvalidWorkoutIDs)
}

func TestLoadAIPlanResponse(t *testing.T) {
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	server := &Server{store: store}

	plan := db.AiPlan{
		ID:     1,
		UserID: 1,
	}

	store.EXPECT().ListAIPlanDaysForPlan(gomock.Any(), plan.ID).Return([]db.AiPlanDay{{ID: 10}}, nil)
	store.EXPECT().ListAIPlanDayWorkoutsForPlan(gomock.Any(), plan.ID).Return([]db.ListAIPlanDayWorkoutsForPlanRow{{ID: 100, DayID: 10}}, nil)
	store.EXPECT().ListAIPlanDayMealsForPlan(gomock.Any(), plan.ID).Return([]db.ListAIPlanDayMealsForPlanRow{{ID: 1000, DayID: 10}}, nil)

	resp, err := server.loadAIPlanResponse(context.Background(), plan)
	require.NoError(t, err)
	require.Equal(t, plan.ID, resp.ID)
	require.Len(t, resp.Days, 1)
	require.Len(t, resp.Days[0].Workouts, 1)
	require.Len(t, resp.Days[0].Meals, 1)
}

func TestIsLowQualityWorkoutTitleUnit(t *testing.T) {
	require.True(t, isLowQualityWorkoutTitle("hehe"))
	require.True(t, isLowQualityWorkoutTitle("test test"))
	require.True(t, isLowQualityWorkoutTitle("a"))
	require.False(t, isLowQualityWorkoutTitle("Upper Body Power"))
}

func TestUniqueWorkoutIDs(t *testing.T) {
	days := []aiPlannerDay{
		{Workouts: []aiPlannerDayWorkout{{WorkoutID: 2}, {WorkoutID: 1}}},
		{Workouts: []aiPlannerDayWorkout{{WorkoutID: 1}, {WorkoutID: 3}}},
	}
	ids := uniqueWorkoutIDs(days)
	require.Equal(t, []int32{1, 2, 3}, ids)
}

func TestShiftDifficulty(t *testing.T) {
	require.Equal(t, db.DifficultyLevelINTERMEDIATE, shiftDifficulty(db.DifficultyLevelBEGINNER, 1))
	require.Equal(t, db.DifficultyLevelADVANCED, shiftDifficulty(db.DifficultyLevelINTERMEDIATE, 1))
	require.Equal(t, db.DifficultyLevelADVANCED, shiftDifficulty(db.DifficultyLevelADVANCED, 1))
	require.Equal(t, db.DifficultyLevelBEGINNER, shiftDifficulty(db.DifficultyLevelBEGINNER, -1))
}

func TestCalculateAge(t *testing.T) {
	dob := time.Now().AddDate(-25, 0, 0)
	require.Equal(t, 25, calculateAge(dob, time.Now()))

	childDob := time.Now().AddDate(-5, 0, 0)
	require.Equal(t, 18, calculateAge(childDob, time.Now()))
}

func TestAIPlannerInternalHelpers(t *testing.T) {
	server := &Server{}

	// Test aiPlanner() lazy initialization
	planner := server.aiPlanner()
	require.NotNil(t, planner)
	require.Equal(t, planner, server.planner)

	// Test aiPlannerNow() default
	now := server.aiPlannerNow()
	require.WithinDuration(t, time.Now(), now, time.Second)

	// Test aiPlannerNow() with custom now
	fixedTime := time.Date(2026, 1, 1, 0, 0, 0, 0, time.UTC)
	server.planner = NewRuleBasedAIPlanner(func() time.Time { return fixedTime })
	require.Equal(t, fixedTime, server.aiPlannerNow())
}

func TestResolvePlanStartDate(t *testing.T) {
	fixedTime := time.Date(2026, 5, 9, 10, 0, 0, 0, time.UTC)
	server := &Server{
		planner: NewRuleBasedAIPlanner(func() time.Time { return fixedTime }),
	}

	testCases := []struct {
		name     string
		raw      string
		expected time.Time
		wantErr  bool
	}{
		{
			name:     "Empty string",
			raw:      "",
			expected: dateOnly(fixedTime),
			wantErr:  false,
		},
		{
			name:     "Valid date",
			raw:      "2026-12-25",
			expected: time.Date(2026, 12, 25, 0, 0, 0, 0, time.UTC),
			wantErr:  false,
		},
		{
			name:     "Invalid format",
			raw:      "09-05-2026",
			expected: time.Time{},
			wantErr:  true,
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			res, err := server.resolvePlanStartDate(tc.raw)
			if tc.wantErr {
				require.Error(t, err)
			} else {
				require.NoError(t, err)
				require.Equal(t, tc.expected, res)
			}
		})
	}
}

type mockPlanner struct {
	generatePlanFn func(ctx context.Context, input AIPlannerGenerateInput) (aiPlannerPlan, error)
	adjustPlanFn   func(ctx context.Context, input AIPlannerAdjustInput) (aiPlannerPlan, error)
}

func (m *mockPlanner) GeneratePlan(ctx context.Context, input AIPlannerGenerateInput) (aiPlannerPlan, error) {
	return m.generatePlanFn(ctx, input)
}

func (m *mockPlanner) AdjustPlan(ctx context.Context, input AIPlannerAdjustInput) (aiPlannerPlan, error) {
	return m.adjustPlanFn(ctx, input)
}

func TestAIPlanFoodsFromLookup(t *testing.T) {
	results := []FoodLookupCandidate{
		{
			Food: db.Food{
				ID:       1,
				Name:     "Apple",
				Calories: sql.NullFloat64{Float64: 52, Valid: true},
				ProteinG: sql.NullFloat64{Float64: 0.3, Valid: true},
				CarbsG:   sql.NullFloat64{Float64: 14, Valid: true},
				FatG:     sql.NullFloat64{Float64: 0.2, Valid: true},
				IsPublic: sql.NullBool{Bool: true, Valid: true},
			},
			RankScore: 0.9,
		},
		{
			Food: db.Food{
				ID:       1, // Duplicate ID
				Name:     "Apple 2",
				IsPublic: sql.NullBool{Bool: true, Valid: true},
			},
		},
		{
			Food: db.Food{
				ID:       2,
				Name:     "Private Food",
				IsPublic: sql.NullBool{Bool: false, Valid: true},
			},
		},
		{
			Food: db.Food{
				ID:       3,
				Name:     "Zero Calories",
				Calories: sql.NullFloat64{Float64: 0, Valid: true},
				IsPublic: sql.NullBool{Bool: true, Valid: true},
			},
		},
	}

	items := aiPlanFoodsFromLookup(results)
	require.Len(t, items, 1)
	require.Equal(t, int32(1), items[0].ID)
	require.Equal(t, "Apple", items[0].Name)
}

func TestLoadAIPlannerContext(t *testing.T) {
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	server := &Server{store: store}
	userID := int32(1)
	startDate := time.Now()

	// Case 1: User not found
	store.EXPECT().GetUserById(gomock.Any(), userID).Return(db.User{}, sql.ErrNoRows)
	ctx, err := server.loadAIPlannerContext(context.Background(), userID, startDate)
	require.ErrorIs(t, err, sql.ErrNoRows)
	require.Empty(t, ctx)

	// Case 2: No candidate workouts
	store.EXPECT().GetUserById(gomock.Any(), userID).Return(db.User{ID: userID}, nil)
	store.EXPECT().ListAIPlanCandidateWorkouts(gomock.Any(), gomock.Any()).Return([]db.ListAIPlanCandidateWorkoutsRow{}, nil)
	ctx, err = server.loadAIPlannerContext(context.Background(), userID, startDate)
	require.ErrorIs(t, err, errAIPlanNoCandidateWorkouts)

	// Case 3: List workouts error
	store.EXPECT().GetUserById(gomock.Any(), userID).Return(db.User{ID: userID}, nil)
	store.EXPECT().ListAIPlanCandidateWorkouts(gomock.Any(), gomock.Any()).Return(nil, sql.ErrConnDone)
	ctx, err = server.loadAIPlannerContext(context.Background(), userID, startDate)
	require.ErrorIs(t, err, sql.ErrConnDone)

	// Case 4: Success
	store.EXPECT().GetUserById(gomock.Any(), userID).Return(db.User{ID: userID}, nil)
	store.EXPECT().ListAIPlanCandidateWorkouts(gomock.Any(), gomock.Any()).Return([]db.ListAIPlanCandidateWorkoutsRow{
		{ID: 10, Title: "W1", CreatedFor: sql.NullInt32{Int32: userID, Valid: true}},
	}, nil)
	ctx, err = server.loadAIPlannerContext(context.Background(), userID, startDate)
	require.NoError(t, err)
	require.Equal(t, userID, ctx.profile.ID)
	require.Len(t, ctx.candidates, 1)
	require.Equal(t, int32(10), ctx.candidates[0].ID)
}

func TestPersistAndLoadAIPlan(t *testing.T) {
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	server := &Server{store: store}
	userID := int32(1)
	profile := db.User{ID: userID, Gender: "male", HeightCm: 180, WeightKg: 80, ActiveType: db.ActiveTypeMODERATELYACTIVE, DateOfBirth: time.Now().AddDate(-30, 0, 0)}
	plan := aiPlannerPlan{
		Title: "Test Plan",
		Days: []aiPlannerDay{
			{
				DayNumber: 1,
				Workouts:  []aiPlannerDayWorkout{{WorkoutID: 101}},
				Meals:     []aiPlannerMeal{{MealTime: db.MealTimeBREAKFAST, FoodID: func() *int32 { i := int32(201); return &i }()}},
			},
		},
	}

	// Case 1: Missing workout ids are unlinked instead of failing hard.
	store.EXPECT().GetAIPlanWorkoutsByIDs(gomock.Any(), gomock.Any()).Times(1).Return([]db.GetAIPlanWorkoutsByIDsRow{}, nil)
	store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
		return fn(store)
	})
	store.EXPECT().GetCurrentAIPlan(gomock.Any(), userID).Return(db.AiPlan{}, sql.ErrNoRows)
	store.EXPECT().DeactivateCurrentAIPlans(gomock.Any(), userID).Return(nil)
	store.EXPECT().ClearRecommendedAIPlans(gomock.Any(), userID).Return(nil)
	store.EXPECT().CreateAIPlan(gomock.Any(), gomock.Any()).Return(db.AiPlan{ID: 1, UserID: userID}, nil)
	expectCreateInitialPlanPersonalizationLog(t, store, userID, 1)
	store.EXPECT().CreateAIPlanDay(gomock.Any(), gomock.Any()).Return(db.AiPlanDay{ID: 10}, nil)
	store.EXPECT().CreateAIPlanDayWorkout(gomock.Any(), gomock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.CreateAIPlanDayWorkoutParams) (db.AiPlanDayWorkout, error) {
			require.False(t, arg.WorkoutID.Valid)
			return db.AiPlanDayWorkout{}, nil
		},
	)
	store.EXPECT().CreateAIPlanDayMeal(gomock.Any(), gomock.Any()).Return(db.AiPlanDayMeal{}, nil)
	store.EXPECT().ListAIPlanDaysForPlan(gomock.Any(), int32(1)).Return([]db.AiPlanDay{{ID: 10}}, nil)
	store.EXPECT().ListAIPlanDayWorkoutsForPlan(gomock.Any(), int32(1)).Return([]db.ListAIPlanDayWorkoutsForPlanRow{}, nil)
	store.EXPECT().ListAIPlanDayMealsForPlan(gomock.Any(), int32(1)).Return([]db.ListAIPlanDayMealsForPlanRow{}, nil)
	resp, err := server.persistAndLoadAIPlan(context.Background(), userID, profile, plan, sql.NullInt32{}, db.NullAiPlanAdjustmentType{}, featureAccessDecision{}, false)
	require.NoError(t, err)
	require.Equal(t, int32(1), resp.ID)

	// Case 2: Transaction fails
	plan = aiPlannerPlan{
		Title: "Test Plan",
		Days: []aiPlannerDay{
			{
				DayNumber: 1,
				Workouts:  []aiPlannerDayWorkout{{WorkoutID: 101}},
				Meals:     []aiPlannerMeal{{MealTime: db.MealTimeBREAKFAST, FoodID: func() *int32 { i := int32(201); return &i }()}},
			},
		},
	}
	store.EXPECT().GetAIPlanWorkoutsByIDs(gomock.Any(), gomock.Any()).Times(2).Return([]db.GetAIPlanWorkoutsByIDsRow{{ID: 101}}, nil)
	store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).Return(sql.ErrTxDone)
	_, err = server.persistAndLoadAIPlan(context.Background(), userID, profile, plan, sql.NullInt32{}, db.NullAiPlanAdjustmentType{}, featureAccessDecision{}, false)
	require.ErrorIs(t, err, sql.ErrTxDone)

	// Case 3: Success
	plan = aiPlannerPlan{
		Title: "Test Plan",
		Days: []aiPlannerDay{
			{
				DayNumber: 1,
				Workouts:  []aiPlannerDayWorkout{{WorkoutID: 101}},
				Meals:     []aiPlannerMeal{{MealTime: db.MealTimeBREAKFAST, FoodID: func() *int32 { i := int32(201); return &i }()}},
			},
		},
	}
	store.EXPECT().GetAIPlanWorkoutsByIDs(gomock.Any(), gomock.Any()).Times(2).Return([]db.GetAIPlanWorkoutsByIDsRow{{ID: 101}}, nil)
	store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
		return fn(store)
	})
	store.EXPECT().GetCurrentAIPlan(gomock.Any(), userID).Return(db.AiPlan{}, sql.ErrNoRows)
	store.EXPECT().DeactivateCurrentAIPlans(gomock.Any(), userID).Return(nil)
	store.EXPECT().ClearRecommendedAIPlans(gomock.Any(), userID).Return(nil)
	store.EXPECT().CreateAIPlan(gomock.Any(), gomock.Any()).Return(db.AiPlan{ID: 1, UserID: userID}, nil)
	expectCreateInitialPlanPersonalizationLog(t, store, userID, 1)
	store.EXPECT().CreateAIPlanDay(gomock.Any(), gomock.Any()).Return(db.AiPlanDay{ID: 10}, nil)
	store.EXPECT().CreateAIPlanDayWorkout(gomock.Any(), gomock.Any()).Return(db.AiPlanDayWorkout{}, nil)
	store.EXPECT().CreateAIPlanDayMeal(gomock.Any(), gomock.Any()).Return(db.AiPlanDayMeal{}, nil)

	// loadAIPlanResponse mocks
	store.EXPECT().ListAIPlanDaysForPlan(gomock.Any(), int32(1)).Return([]db.AiPlanDay{{ID: 10}}, nil)
	store.EXPECT().ListAIPlanDayWorkoutsForPlan(gomock.Any(), int32(1)).Return([]db.ListAIPlanDayWorkoutsForPlanRow{}, nil)
	store.EXPECT().ListAIPlanDayMealsForPlan(gomock.Any(), int32(1)).Return([]db.ListAIPlanDayMealsForPlanRow{}, nil)

	resp, err = server.persistAndLoadAIPlan(context.Background(), userID, profile, plan, sql.NullInt32{}, db.NullAiPlanAdjustmentType{}, featureAccessDecision{}, false)
	require.NoError(t, err)
	require.Equal(t, int32(1), resp.ID)

}

func TestPersistAndLoadAIPlanNotifiesWhenReplacingCurrentPlan(t *testing.T) {
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	server := &Server{store: store}
	userID := int32(1)
	profile := db.User{ID: userID, Gender: "male", HeightCm: 180, WeightKg: 80, ActiveType: db.ActiveTypeMODERATELYACTIVE, DateOfBirth: time.Now().AddDate(-30, 0, 0)}
	plan := aiPlannerPlan{
		Title: "Test Plan",
		Days: []aiPlannerDay{
			{
				DayNumber: 1,
				Workouts:  []aiPlannerDayWorkout{{WorkoutID: 101}},
				Meals:     []aiPlannerMeal{{MealTime: db.MealTimeBREAKFAST, FoodID: func() *int32 { i := int32(201); return &i }()}},
			},
		},
	}

	store.EXPECT().GetAIPlanWorkoutsByIDs(gomock.Any(), gomock.Any()).Times(2).Return([]db.GetAIPlanWorkoutsByIDsRow{{ID: 101}}, nil)
	store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
		return fn(store)
	})
	store.EXPECT().GetCurrentAIPlan(gomock.Any(), userID).Return(db.AiPlan{ID: 55, UserID: userID, IsCurrent: true}, nil)
	store.EXPECT().DeactivateCurrentAIPlans(gomock.Any(), userID).Return(nil)
	store.EXPECT().ClearRecommendedAIPlans(gomock.Any(), userID).Return(nil)
	store.EXPECT().CreateAIPlan(gomock.Any(), gomock.Any()).Return(db.AiPlan{ID: 77, UserID: userID}, nil)
	expectCreateInitialPlanPersonalizationLog(t, store, userID, 77)
	store.EXPECT().CreateAIPlanDay(gomock.Any(), gomock.Any()).Return(db.AiPlanDay{ID: 10}, nil)
	store.EXPECT().CreateAIPlanDayWorkout(gomock.Any(), gomock.Any()).Return(db.AiPlanDayWorkout{}, nil)
	store.EXPECT().CreateAIPlanDayMeal(gomock.Any(), gomock.Any()).Return(db.AiPlanDayMeal{}, nil)
	store.EXPECT().ListAIPlanDaysForPlan(gomock.Any(), int32(77)).Return([]db.AiPlanDay{{ID: 10}}, nil)
	store.EXPECT().ListAIPlanDayWorkoutsForPlan(gomock.Any(), int32(77)).Return([]db.ListAIPlanDayWorkoutsForPlanRow{}, nil)
	store.EXPECT().ListAIPlanDayMealsForPlan(gomock.Any(), int32(77)).Return([]db.ListAIPlanDayMealsForPlanRow{}, nil)
	store.EXPECT().CreateNotification(gomock.Any(), gomock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
			require.Equal(t, userID, arg.UserID)
			require.Equal(t, notificationTypeAIPlanUpdated, arg.Type)
			require.Equal(t, "AI Coach plan updated", arg.Title)
			return db.Notification{ID: 88, UserID: arg.UserID, Type: arg.Type, Title: arg.Title, Body: arg.Body}, nil
		},
	)

	resp, err := server.persistAndLoadAIPlan(context.Background(), userID, profile, plan, sql.NullInt32{}, db.NullAiPlanAdjustmentType{}, featureAccessDecision{}, false)
	require.NoError(t, err)
	require.Equal(t, int32(77), resp.ID)
}

func TestBuildAIPlanPersonalizationLogData(t *testing.T) {
	profile := db.User{
		ID:          7,
		Gender:      "male",
		HeightCm:    180,
		WeightKg:    82,
		ActiveType:  db.ActiveTypeMODERATELYACTIVE,
		DateOfBirth: time.Date(1994, time.January, 10, 0, 0, 0, 0, time.UTC),
	}
	plan := aiPlannerPlan{
		Title:           "7-Day Muscle Gain Plan",
		Summary:         "summary",
		PrimaryGoal:     nullUserGoal(db.UserGoalMUSCLEGAIN),
		SessionsPerWeek: 4,
		DailyTargets:    aiPlannerTargets{Calories: 3000, ProteinG: 164, CarbsG: 320, FatG: 83},
		Days:            make([]aiPlannerDay, 7),
	}

	t.Run("initial plan populates meaningful input context and baseline rule", func(t *testing.T) {
		data := buildAIPlanPersonalizationLogData(profile, plan, db.NullAiPlanAdjustmentType{})

		// Real values available today must be populated, not left zero.
		require.Equal(t, 82.0, data.InputContext.WeightKg)
		require.Greater(t, data.InputContext.CurrentTDEE, 0.0)
		// Historical signals are not wired up yet and should stay zero.
		require.Zero(t, data.InputContext.WeightTrend14dPct)
		require.Zero(t, data.InputContext.AdherenceScoreNutrition)
		require.Zero(t, data.InputContext.AdherenceScoreWorkouts)
		require.Zero(t, data.InputContext.WeighInCount14d)

		require.Len(t, data.RuleEvaluations, 1)
		require.Equal(t, "goal_based_target_generation", data.RuleEvaluations[0].RuleName)
		require.Equal(t, "applied", data.RuleEvaluations[0].Status)
		require.Contains(t, data.RuleEvaluations[0].Evidence, "sessions_per_week=4")
		require.Contains(t, data.RuleEvaluations[0].Evidence, "daily_calories=3000")

		require.Len(t, data.OutputSuggestions, 1)
		require.Equal(t, "ai_plan", data.OutputSuggestions[0].Type)
		require.Equal(t, int32(3000), data.OutputSuggestions[0].DailyCalories)
		require.Equal(t, int32(4), data.OutputSuggestions[0].SessionsPerWeek)
		require.Equal(t, 7, data.OutputSuggestions[0].PlannedDayCount)
		require.Empty(t, data.OutputSuggestions[0].AdjustmentApplied)

		// The whole payload must round-trip cleanly as JSON.
		raw, err := json.Marshal(data)
		require.NoError(t, err)
		require.True(t, json.Valid(raw))
	})

	t.Run("manual refresh records the applied adjustment", func(t *testing.T) {
		data := buildAIPlanPersonalizationLogData(profile, plan, db.NullAiPlanAdjustmentType{
			AiPlanAdjustmentType: db.AiPlanAdjustmentTypeHARDER,
			Valid:                true,
		})
		require.Len(t, data.OutputSuggestions, 1)
		require.Equal(t, string(db.AiPlanAdjustmentTypeHARDER), data.OutputSuggestions[0].AdjustmentApplied)
	})
}

func TestListAIPlansAPI(t *testing.T) {
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	user := db.User{ID: 1}
	server := newTestServer(t, store)

	store.EXPECT().
		ListAIPlansForUser(gomock.Any(), user.ID).
		Return([]db.AiPlan{
			{ID: 1, UserID: user.ID, Title: "Current", IsCurrent: true, IsRecommended: true},
			{ID: 2, UserID: user.ID, Title: "Older", Status: db.AiPlanStatusSUPERSEDED},
		}, nil)

	recorder := httptest.NewRecorder()
	ctx, _ := gin.CreateTestContext(recorder)
	ctx.Request = httptest.NewRequest(http.MethodGet, "/api/ai/plans", nil)
	ctx.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})

	server.ListAIPlans(ctx)

	require.Equal(t, http.StatusOK, recorder.Code)
	require.Contains(t, recorder.Body.String(), "\"plans\"")
	require.Contains(t, recorder.Body.String(), "\"is_current\":true")
}

func TestSetCurrentAIPlanAPI(t *testing.T) {
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	user := db.User{ID: 1}
	server := newTestServer(t, store)

	selected := db.AiPlan{ID: 7, UserID: user.ID, Title: "Selected", IsCurrent: true}
	store.EXPECT().
		ExecTx(gomock.Any(), gomock.Any()).
		DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
			return fn(store)
		})
	store.EXPECT().
		GetAIPlanByIDForUser(gomock.Any(), db.GetAIPlanByIDForUserParams{ID: 7, UserID: user.ID}).
		Return(db.AiPlan{ID: 7, UserID: user.ID}, nil)
	store.EXPECT().DeactivateCurrentAIPlans(gomock.Any(), user.ID).Return(nil)
	store.EXPECT().
		MarkAIPlanCurrent(gomock.Any(), db.MarkAIPlanCurrentParams{ID: 7, UserID: user.ID}).
		Return(selected, nil)
	store.EXPECT().ListAIPlanDaysForPlan(gomock.Any(), selected.ID).Return([]db.AiPlanDay{}, nil)
	store.EXPECT().ListAIPlanDayWorkoutsForPlan(gomock.Any(), selected.ID).Return([]db.ListAIPlanDayWorkoutsForPlanRow{}, nil)
	store.EXPECT().ListAIPlanDayMealsForPlan(gomock.Any(), selected.ID).Return([]db.ListAIPlanDayMealsForPlanRow{}, nil)

	recorder := httptest.NewRecorder()
	ctx, _ := gin.CreateTestContext(recorder)
	ctx.Params = gin.Params{{Key: "id", Value: "7"}}
	ctx.Request = httptest.NewRequest(http.MethodPost, "/api/ai/plans/7/current", nil)
	ctx.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})

	server.SetCurrentAIPlan(ctx)

	require.Equal(t, http.StatusOK, recorder.Code)
	require.Contains(t, recorder.Body.String(), "\"id\":7")
	require.Contains(t, recorder.Body.String(), "\"is_current\":true")
}

func TestGenerateAIPlanAPI(t *testing.T) {
	user := db.User{ID: 1}

	testCases := []struct {
		name          string
		body          string
		setupAuth     func(c *gin.Context)
		buildStubs    func(store *mockdb.MockStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Invalid JSON",
			body: "invalid",
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "Resolve start date fails",
			body: `{"start_date": "invalid"}`,
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				stubAIPlanGenerationAccess(
					store,
					[]db.ListActiveSubscriptionEntitlementsForUserRow{{
						Features: []string{featureAIPlanGeneration},
					}},
					nil,
					nil,
				)
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "Forbidden without entitlement",
			body: `{}`,
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				stubAIPlanGenerationAccess(store, nil, nil, nil)
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name: "Load context fails - No workouts",
			body: `{}`,
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				stubAIPlanGenerationAccess(
					store,
					[]db.ListActiveSubscriptionEntitlementsForUserRow{{
						Features: []string{featureAIPlanGeneration},
					}},
					nil,
					nil,
				)
				store.EXPECT().GetUserById(gomock.Any(), user.ID).Return(user, nil)
				store.EXPECT().ListExercises(gomock.Any(), gomock.Any()).Return([]db.ListExercisesRow{}, nil)
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusConflict, recorder.Code)
			},
		},
		{
			name: "Success",
			body: `{}`,
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				stubAIPlanGenerationAccess(
					store,
					nil,
					nil,
					[]db.FeatureCreditGrant{{
						ID:                 99,
						UserID:             user.ID,
						FeatureMachineName: featureAIPlanGeneration,
						RemainingCredits:   1,
					}},
				)
				store.EXPECT().GetUserById(gomock.Any(), user.ID).Return(user, nil)
				store.EXPECT().ListExercises(gomock.Any(), gomock.Any()).Times(4).Return([]db.ListExercisesRow{{
					ID:   "ex-1",
					Name: "Squat",
				}}, nil)
				nextWorkoutID := int32(10)
				store.EXPECT().CreateWorkoutTx(gomock.Any(), gomock.Any()).Times(4).DoAndReturn(
					func(ctx context.Context, arg db.CreateWorkoutRequest) (db.Workout, error) {
						workoutID := nextWorkoutID
						nextWorkoutID++
						return db.Workout{
							ID:             workoutID,
							Title:          arg.Title,
							Description:    arg.Description,
							Difficulty:     db.DifficultyLevel(arg.Difficulty),
							Category:       db.WorkoutCategory(arg.Category),
							DurationMin:    arg.DurationMin,
							CaloriesBurned: arg.CaloriesBurned,
							CreatedBy:      user.ID,
							CreatedFor:     sql.NullInt32{Int32: user.ID, Valid: true},
						}, nil
					},
				)

				// persistAndLoadAIPlan mocks
				store.EXPECT().GetAIPlanWorkoutsByIDs(gomock.Any(), gomock.Any()).Times(2).Return([]db.GetAIPlanWorkoutsByIDsRow{
					{ID: 10},
					{ID: 11},
					{ID: 12},
					{ID: 13},
				}, nil)
				store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
					return fn(store)
				})
				store.EXPECT().GetFeatureCreditGrant(gomock.Any(), int64(99)).Return(db.FeatureCreditGrant{
					ID:                 99,
					UserID:             user.ID,
					FeatureMachineName: featureAIPlanGeneration,
					RemainingCredits:   1,
				}, nil)
				store.EXPECT().UpdateFeatureCreditGrantRemainingCredits(gomock.Any(), db.UpdateFeatureCreditGrantRemainingCreditsParams{
					ID:               99,
					RemainingCredits: 0,
				}).Return(db.FeatureCreditGrant{
					ID:                 99,
					UserID:             user.ID,
					FeatureMachineName: featureAIPlanGeneration,
					RemainingCredits:   0,
				}, nil)
				store.EXPECT().GetCurrentAIPlan(gomock.Any(), user.ID).Return(db.AiPlan{}, sql.ErrNoRows)
				store.EXPECT().DeactivateCurrentAIPlans(gomock.Any(), user.ID).Return(nil)
				store.EXPECT().ClearRecommendedAIPlans(gomock.Any(), user.ID).Return(nil)
				store.EXPECT().CreateAIPlan(gomock.Any(), gomock.Any()).Return(db.AiPlan{ID: 1, UserID: user.ID}, nil)
				expectCreateInitialPlanPersonalizationLog(t, store, user.ID, 1)
				store.EXPECT().CreateAIPlanDay(gomock.Any(), gomock.Any()).Times(7).Return(db.AiPlanDay{ID: 100}, nil)
				store.EXPECT().CreateAIPlanDayWorkout(gomock.Any(), gomock.Any()).Times(4).Return(db.AiPlanDayWorkout{}, nil)
				store.EXPECT().CreateAIPlanDayMeal(gomock.Any(), gomock.Any()).Times(28).Return(db.AiPlanDayMeal{}, nil)
				store.EXPECT().ListAIPlanDaysForPlan(gomock.Any(), int32(1)).Return([]db.AiPlanDay{{ID: 100}}, nil)
				store.EXPECT().ListAIPlanDayWorkoutsForPlan(gomock.Any(), int32(1)).Return([]db.ListAIPlanDayWorkoutsForPlanRow{}, nil)
				store.EXPECT().ListAIPlanDayMealsForPlan(gomock.Any(), int32(1)).Return([]db.ListAIPlanDayMealsForPlanRow{}, nil)
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			ctrl := gomock.NewController(t)
			defer ctrl.Finish()

			store := mockdb.NewMockStore(ctrl)
			tc.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()
			c, _ := gin.CreateTestContext(recorder)
			tc.setupAuth(c)

			c.Request = httptest.NewRequest(http.MethodPost, "/ai-plan", bytes.NewBufferString(tc.body))
			server.GenerateAIPlan(c)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestGetCurrentAIPlanAPI(t *testing.T) {
	user := db.User{ID: 1}

	testCases := []struct {
		name          string
		setupAuth     func(c *gin.Context)
		buildStubs    func(store *mockdb.MockStore)
		setupPlanner  func(m *mockPlanner)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Not found",
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().GetCurrentAIPlan(gomock.Any(), user.ID).Return(db.AiPlan{}, sql.ErrNoRows)
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
		{
			name: "Internal error",
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().GetCurrentAIPlan(gomock.Any(), user.ID).Return(db.AiPlan{}, sql.ErrConnDone)
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "Success",
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().GetCurrentAIPlan(gomock.Any(), user.ID).Return(db.AiPlan{ID: 123}, nil)
				store.EXPECT().ListAIPlanDaysForPlan(gomock.Any(), int32(123)).Return([]db.AiPlanDay{}, nil)
				store.EXPECT().ListAIPlanDayWorkoutsForPlan(gomock.Any(), int32(123)).Return([]db.ListAIPlanDayWorkoutsForPlanRow{}, nil)
				store.EXPECT().ListAIPlanDayMealsForPlan(gomock.Any(), int32(123)).Return([]db.ListAIPlanDayMealsForPlanRow{}, nil)
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "Deleted workout link still renders from snapshots",
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().GetCurrentAIPlan(gomock.Any(), user.ID).Return(db.AiPlan{
					ID:            124,
					UserID:        user.ID,
					IsCurrent:     true,
					IsRecommended: true,
				}, nil)
				store.EXPECT().ListAIPlanDaysForPlan(gomock.Any(), int32(124)).Return([]db.AiPlanDay{
					{ID: 22, DayNumber: 1},
				}, nil)
				store.EXPECT().ListAIPlanDayWorkoutsForPlan(gomock.Any(), int32(124)).Return([]db.ListAIPlanDayWorkoutsForPlanRow{
					{
						ID:                      501,
						DayID:                   22,
						PlanID:                  124,
						WorkoutID:               sql.NullInt32{},
						WorkoutTitleSnapshot:    "Archived Strength Day",
						WorkoutCategorySnapshot: db.NullWorkoutCategory{WorkoutCategory: db.WorkoutCategorySTRENGTH, Valid: true},
						DifficultySnapshot:      db.NullDifficultyLevel{DifficultyLevel: db.DifficultyLevelINTERMEDIATE, Valid: true},
						DurationMinSnapshot:     45,
						CaloriesBurnedSnapshot:  320,
					},
				}, nil)
				store.EXPECT().ListAIPlanDayMealsForPlan(gomock.Any(), int32(124)).Return([]db.ListAIPlanDayMealsForPlanRow{}, nil)
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp aiPlanResponse
				require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
				require.True(t, resp.IsCurrent)
				require.True(t, resp.IsRecommended)
				require.Len(t, resp.Days, 1)
				require.Len(t, resp.Days[0].Workouts, 1)
				require.Equal(t, int32(0), resp.Days[0].Workouts[0].WorkoutID)
				require.Equal(t, "Archived Strength Day", resp.Days[0].Workouts[0].Title)
				require.NotNil(t, resp.Days[0].Workouts[0].Category)
				require.Equal(t, "STRENGTH", *resp.Days[0].Workouts[0].Category)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			ctrl := gomock.NewController(t)
			defer ctrl.Finish()

			store := mockdb.NewMockStore(ctrl)
			tc.buildStubs(store)

			planner := &mockPlanner{}
			if tc.setupPlanner != nil {
				tc.setupPlanner(planner)
			}
			server := &Server{store: store, planner: planner}
			recorder := httptest.NewRecorder()
			c, _ := gin.CreateTestContext(recorder)
			tc.setupAuth(c)

			c.Request = httptest.NewRequest(http.MethodGet, "/ai-plan/current", nil)
			server.GetCurrentAIPlan(c)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestGetAIPlanCalendarAPI(t *testing.T) {
	user := db.User{ID: 1}

	testCases := []struct {
		name          string
		id            string
		setupAuth     func(c *gin.Context)
		buildStubs    func(store *mockdb.MockStore)
		setupPlanner  func(m *mockPlanner)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Invalid ID",
			id:   "abc",
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "Not found",
			id:   "1",
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().GetAIPlanByIDForUser(gomock.Any(), db.GetAIPlanByIDForUserParams{ID: 1, UserID: user.ID}).Return(db.AiPlan{}, sql.ErrNoRows)
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			ctrl := gomock.NewController(t)
			defer ctrl.Finish()

			store := mockdb.NewMockStore(ctrl)
			tc.buildStubs(store)

			planner := &mockPlanner{}
			if tc.setupPlanner != nil {
				tc.setupPlanner(planner)
			}
			server := &Server{store: store, planner: planner}
			recorder := httptest.NewRecorder()
			c, _ := gin.CreateTestContext(recorder)
			tc.setupAuth(c)

			c.Params = gin.Params{{Key: "id", Value: tc.id}}
			c.Request = httptest.NewRequest(http.MethodGet, "/ai-plan/1/calendar", nil)
			server.GetAIPlanCalendar(c)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestAdjustAIPlanAPI(t *testing.T) {
	user := db.User{ID: 1}

	testCases := []struct {
		name          string
		id            string
		body          string
		setupAuth     func(c *gin.Context)
		buildStubs    func(store *mockdb.MockStore)
		setupPlanner  func(m *mockPlanner)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Invalid Adjustment",
			id:   "1",
			body: `{"adjustment": "invalid"}`,
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "Plan not found",
			id:   "1",
			body: `{"adjustment": "harder"}`,
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().GetAIPlanByIDForUser(gomock.Any(), gomock.Any()).Return(db.AiPlan{}, sql.ErrNoRows)
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
		{
			name: "Forbidden without entitlement",
			id:   "123",
			body: `{"adjustment": "harder"}`,
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().GetAIPlanByIDForUser(
					gomock.Any(),
					db.GetAIPlanByIDForUserParams{ID: 123, UserID: user.ID},
				).Return(db.AiPlan{ID: 123, UserID: user.ID}, nil)
				stubAIPlanGenerationAccess(store, nil, nil, nil)
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name: "Success",
			id:   "123",
			body: `{"adjustment": "harder"}`,
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().GetAIPlanByIDForUser(gomock.Any(), db.GetAIPlanByIDForUserParams{ID: 123, UserID: user.ID}).Return(db.AiPlan{ID: 123, SessionsPerWeek: 3}, nil)
				stubAIPlanGenerationAccess(
					store,
					[]db.ListActiveSubscriptionEntitlementsForUserRow{{
						Features: []string{featureAIPlanGeneration},
					}},
					nil,
					nil,
				)
				store.EXPECT().ListAIPlanDayWorkoutsForPlan(gomock.Any(), int32(123)).Return([]db.ListAIPlanDayWorkoutsForPlanRow{}, nil)
				store.EXPECT().GetUserById(gomock.Any(), user.ID).Return(user, nil)
				store.EXPECT().ListAIPlanCandidateWorkouts(gomock.Any(), gomock.Any()).Return([]db.ListAIPlanCandidateWorkoutsRow{{ID: 10}}, nil)

				// persistAndLoadAIPlan mocks
				store.EXPECT().GetAIPlanWorkoutsByIDs(gomock.Any(), gomock.Any()).Times(2).Return([]db.GetAIPlanWorkoutsByIDsRow{{ID: 10}}, nil)
				store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
					return fn(store)
				})
				store.EXPECT().GetCurrentAIPlan(gomock.Any(), user.ID).Return(db.AiPlan{}, sql.ErrNoRows)
				store.EXPECT().DeactivateCurrentAIPlans(gomock.Any(), user.ID).Return(nil)
				store.EXPECT().ClearRecommendedAIPlans(gomock.Any(), user.ID).Return(nil)
				store.EXPECT().CreateAIPlan(gomock.Any(), gomock.Any()).Return(db.AiPlan{ID: 124, UserID: user.ID}, nil)
				expectCreateManualRefreshPersonalizationLog(t, store, user.ID, 124)
				store.EXPECT().CreateAIPlanDay(gomock.Any(), gomock.Any()).Return(db.AiPlanDay{ID: 200}, nil)
				store.EXPECT().CreateAIPlanDayWorkout(gomock.Any(), gomock.Any()).Return(db.AiPlanDayWorkout{}, nil)
				store.EXPECT().CreateAIPlanDayMeal(gomock.Any(), gomock.Any()).Return(db.AiPlanDayMeal{}, nil)
				store.EXPECT().ListAIPlanDaysForPlan(gomock.Any(), int32(124)).Return([]db.AiPlanDay{{ID: 200}}, nil)
				store.EXPECT().ListAIPlanDayWorkoutsForPlan(gomock.Any(), int32(124)).Return([]db.ListAIPlanDayWorkoutsForPlanRow{}, nil)
				store.EXPECT().ListAIPlanDayMealsForPlan(gomock.Any(), int32(124)).Return([]db.ListAIPlanDayMealsForPlanRow{}, nil)
			},
			setupPlanner: func(m *mockPlanner) {
				m.adjustPlanFn = func(ctx context.Context, input AIPlannerAdjustInput) (aiPlannerPlan, error) {
					return aiPlannerPlan{
						Title: "Adjusted Plan",
						Days: []aiPlannerDay{
							{
								DayNumber: 1,
								Workouts:  []aiPlannerDayWorkout{{WorkoutID: 10}},
								Meals:     []aiPlannerMeal{{MealTime: db.MealTimeBREAKFAST}},
							},
						},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
		{
			name: "Rule-based adjust still works after linked workout deletion",
			id:   "123",
			body: `{"adjustment": "harder"}`,
			setupAuth: func(c *gin.Context) {
				c.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().GetAIPlanByIDForUser(
					gomock.Any(),
					db.GetAIPlanByIDForUserParams{ID: 123, UserID: user.ID},
				).Return(
					db.AiPlan{
						ID:              123,
						UserID:          user.ID,
						Source:          db.AiPlanSourceRULEBASED,
						SessionsPerWeek: 3,
						StartDate:       time.Date(2026, time.May, 15, 0, 0, 0, 0, time.UTC),
					},
					nil,
				)
				stubAIPlanGenerationAccess(
					store,
					[]db.ListActiveSubscriptionEntitlementsForUserRow{{
						Features: []string{featureAIPlanGeneration},
					}},
					nil,
					nil,
				)
				store.EXPECT().ListAIPlanDayWorkoutsForPlan(gomock.Any(), int32(123)).Return([]db.ListAIPlanDayWorkoutsForPlanRow{
					{
						ID:                      1,
						WorkoutID:               sql.NullInt32{},
						DifficultySnapshot:      db.NullDifficultyLevel{DifficultyLevel: db.DifficultyLevelBEGINNER, Valid: true},
						WorkoutCategorySnapshot: db.NullWorkoutCategory{WorkoutCategory: db.WorkoutCategorySTRENGTH, Valid: true},
					},
				}, nil)
				store.EXPECT().GetUserById(gomock.Any(), user.ID).Return(db.User{
					ID:         user.ID,
					Gender:     "male",
					HeightCm:   178,
					WeightKg:   80,
					Goals:      []db.UserGoal{db.UserGoalGENERALFITNESS},
					ActiveType: db.ActiveTypeMODERATELYACTIVE,
				}, nil)
				store.EXPECT().ListExercises(gomock.Any(), gomock.Any()).Times(3).Return([]db.ListExercisesRow{{
					ID:   "ex-1",
					Name: "Squat",
				}}, nil)
				nextWorkoutID := int32(10)
				store.EXPECT().CreateWorkoutTx(gomock.Any(), gomock.Any()).Times(3).DoAndReturn(
					func(ctx context.Context, arg db.CreateWorkoutRequest) (db.Workout, error) {
						workoutID := nextWorkoutID
						nextWorkoutID++
						return db.Workout{
							ID:             workoutID,
							Title:          arg.Title,
							Description:    arg.Description,
							Difficulty:     db.DifficultyLevel(arg.Difficulty),
							Category:       db.WorkoutCategory(arg.Category),
							DurationMin:    arg.DurationMin,
							CaloriesBurned: arg.CaloriesBurned,
							CreatedBy:      user.ID,
							CreatedFor:     sql.NullInt32{Int32: user.ID, Valid: true},
						}, nil
					},
				)
				store.EXPECT().GetAIPlanWorkoutsByIDs(gomock.Any(), gomock.Any()).Times(2).Return([]db.GetAIPlanWorkoutsByIDsRow{
					{ID: 10},
					{ID: 11},
					{ID: 12},
				}, nil)
				store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
					return fn(store)
				})
				store.EXPECT().GetCurrentAIPlan(gomock.Any(), user.ID).Return(db.AiPlan{}, sql.ErrNoRows)
				store.EXPECT().DeactivateCurrentAIPlans(gomock.Any(), user.ID).Return(nil)
				store.EXPECT().ClearRecommendedAIPlans(gomock.Any(), user.ID).Return(nil)
				store.EXPECT().CreateAIPlan(gomock.Any(), gomock.Any()).Return(db.AiPlan{ID: 124, UserID: user.ID}, nil)
				expectCreateManualRefreshPersonalizationLog(t, store, user.ID, 124)
				store.EXPECT().CreateAIPlanDay(gomock.Any(), gomock.Any()).Times(7).Return(db.AiPlanDay{ID: 200}, nil)
				store.EXPECT().CreateAIPlanDayWorkout(gomock.Any(), gomock.Any()).Times(3).Return(db.AiPlanDayWorkout{}, nil)
				store.EXPECT().CreateAIPlanDayMeal(gomock.Any(), gomock.Any()).AnyTimes().Return(db.AiPlanDayMeal{}, nil)
				store.EXPECT().ListAIPlanDaysForPlan(gomock.Any(), int32(124)).Return([]db.AiPlanDay{{ID: 200}}, nil)
				store.EXPECT().ListAIPlanDayWorkoutsForPlan(gomock.Any(), int32(124)).Return([]db.ListAIPlanDayWorkoutsForPlanRow{}, nil)
				store.EXPECT().ListAIPlanDayMealsForPlan(gomock.Any(), int32(124)).Return([]db.ListAIPlanDayMealsForPlanRow{}, nil)
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			ctrl := gomock.NewController(t)
			defer ctrl.Finish()

			store := mockdb.NewMockStore(ctrl)
			tc.buildStubs(store)

			planner := &mockPlanner{}
			if tc.setupPlanner != nil {
				tc.setupPlanner(planner)
			}
			server := &Server{store: store, planner: planner}
			recorder := httptest.NewRecorder()
			c, _ := gin.CreateTestContext(recorder)
			tc.setupAuth(c)

			c.Params = gin.Params{{Key: "id", Value: tc.id}}
			c.Request = httptest.NewRequest(http.MethodPost, "/ai-plan/1/adjust", bytes.NewBufferString(tc.body))
			server.AdjustAIPlan(c)
			tc.checkResponse(t, recorder)
		})
	}
}
