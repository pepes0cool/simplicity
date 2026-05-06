package api

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"io"
	"log"
	"math"
	"net/http"
	"sort"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

var (
	errAIPlanNoCandidateWorkouts = errors.New("no accessible workouts available for AI planning")
	errAIPlanInvalidWorkoutIDs   = errors.New("planner selected invalid workout ids")
)

type AIPlanner interface {
	GeneratePlan(ctx context.Context, input AIPlannerGenerateInput) (aiPlannerPlan, error)
	AdjustPlan(ctx context.Context, input AIPlannerAdjustInput) (aiPlannerPlan, error)
}

type AIPlannerGenerateInput struct {
	Profile        db.User
	Candidates     []aiPlannerWorkout
	FoodCandidates map[db.MealTime][]aiPlannerFood
	StartDate      time.Time
	Override       *aiPlannerOverride
}

type AIPlannerAdjustInput struct {
	AIPlannerGenerateInput
	CurrentPlan db.AiPlan
	Adjustment  db.AiPlanAdjustmentType
}

type aiPlannerOverride struct {
	SessionsPerWeek int32
	DifficultyBias  int
	AdjustmentType  db.NullAiPlanAdjustmentType
}

type aiPlannerWorkout struct {
	ID             int32
	Title          string
	Description    string
	Difficulty     db.DifficultyLevel
	Category       db.WorkoutCategory
	DurationMin    int32
	CaloriesBurned int32
	ImageURL       string
	CreatedBy      int32
	CreatedFor     *int32
	Published      bool
}

type aiPlannerFood struct {
	ID          int32
	Name        string
	Calories    float64
	ProteinG    float64
	CarbsG      float64
	FatG        float64
	LookupScore float64
}

type aiPlannerTargets struct {
	Calories int32
	ProteinG float64
	CarbsG   float64
	FatG     float64
}

type aiPlannerMeal struct {
	MealTime       db.MealTime
	OrderNo        int32
	FoodID         *int32
	FoodName       *string
	TargetCalories int32
	TargetProteinG float64
	TargetCarbsG   float64
	TargetFatG     float64
}

type aiPlannerDayWorkout struct {
	WorkoutID      int32
	Title          string
	Category       db.WorkoutCategory
	Difficulty     db.DifficultyLevel
	DurationMin    int32
	CaloriesBurned int32
}

type aiPlannerDay struct {
	DayNumber int32
	Date      time.Time
	DayType   db.AiPlanDayType
	Focus     string
	Notes     string
	Targets   aiPlannerTargets
	Workouts  []aiPlannerDayWorkout
	Meals     []aiPlannerMeal
}

type aiPlannerPlan struct {
	Title           string
	Summary         string
	PrimaryGoal     db.NullUserGoal
	SessionsPerWeek int32
	DailyTargets    aiPlannerTargets
	StartDate       time.Time
	EndDate         time.Time
	Days            []aiPlannerDay
	AdjustmentType  db.NullAiPlanAdjustmentType
}

type RuleBasedAIPlanner struct {
	now func() time.Time
}

func NewRuleBasedAIPlanner(now func() time.Time) *RuleBasedAIPlanner {
	if now == nil {
		now = time.Now
	}
	return &RuleBasedAIPlanner{now: now}
}

func (p *RuleBasedAIPlanner) GeneratePlan(_ context.Context, input AIPlannerGenerateInput) (aiPlannerPlan, error) {
	return p.buildPlan(input.Profile, input.Candidates, input.FoodCandidates, input.StartDate, input.Override)
}

func (p *RuleBasedAIPlanner) AdjustPlan(_ context.Context, input AIPlannerAdjustInput) (aiPlannerPlan, error) {
	override := aiPlannerOverride{
		SessionsPerWeek: input.CurrentPlan.SessionsPerWeek,
		AdjustmentType: db.NullAiPlanAdjustmentType{
			AiPlanAdjustmentType: input.Adjustment,
			Valid:                true,
		},
	}

	switch input.Adjustment {
	case db.AiPlanAdjustmentTypeEASIER:
		override.DifficultyBias = -1
	case db.AiPlanAdjustmentTypeHARDER:
		override.DifficultyBias = 1
	case db.AiPlanAdjustmentTypeFEWERSESSIONS:
		override.SessionsPerWeek = maxInt32(2, input.CurrentPlan.SessionsPerWeek-1)
	case db.AiPlanAdjustmentTypeMORESESSIONS:
		override.SessionsPerWeek = minInt32(6, input.CurrentPlan.SessionsPerWeek+1)
	}

	return p.buildPlan(input.Profile, input.Candidates, input.FoodCandidates, input.StartDate, &override)
}

func (p *RuleBasedAIPlanner) buildPlan(
	profile db.User,
	candidates []aiPlannerWorkout,
	foodCandidates map[db.MealTime][]aiPlannerFood,
	startDate time.Time,
	override *aiPlannerOverride,
) (aiPlannerPlan, error) {
	if len(candidates) == 0 {
		return aiPlannerPlan{}, errAIPlanNoCandidateWorkouts
	}

	startDate = dateOnly(startDate)
	primaryGoal := resolvePrimaryGoal(profile.Goals)
	sessionCount := decideSessionCount(profile.ActiveType, primaryGoal)
	difficultyBias := 0
	adjustmentType := db.NullAiPlanAdjustmentType{}
	if override != nil {
		if override.SessionsPerWeek > 0 {
			sessionCount = clampInt32(override.SessionsPerWeek, 2, 6)
		}
		difficultyBias = override.DifficultyBias
		adjustmentType = override.AdjustmentType
	}

	baseDifficulty := shiftDifficulty(decideBaseDifficulty(profile.ActiveType, primaryGoal), difficultyBias)
	dailyTargets := calculateDailyTargets(profile, primaryGoal)
	workoutDays := sessionDayNumbers(sessionCount)
	workoutDaySet := make(map[int32]struct{}, len(workoutDays))
	for _, dayNumber := range workoutDays {
		workoutDaySet[dayNumber] = struct{}{}
	}

	categoryCycle := goalCategoryCycle(primaryGoal)
	usageByWorkoutID := make(map[int32]int)
	usageByFoodID := make(map[int32]int)
	days := make([]aiPlannerDay, 0, 7)
	for dayNumber := int32(1); dayNumber <= 7; dayNumber++ {
		currentDate := startDate.AddDate(0, 0, int(dayNumber-1))
		day := aiPlannerDay{
			DayNumber: dayNumber,
			Date:      currentDate,
			Targets:   dailyTargets,
			Meals:     buildMealsForTargets(dailyTargets),
		}

		if _, ok := workoutDaySet[dayNumber]; ok {
			preferredCategory := categoryCycle[(int(dayNumber)-1)%len(categoryCycle)]
			selectedWorkout := selectWorkoutCandidate(profile.ID, candidates, usageByWorkoutID, preferredCategory, baseDifficulty, difficultyBias)
			usageByWorkoutID[selectedWorkout.WorkoutID]++
			day.DayType = db.AiPlanDayTypeWORKOUT
			day.Focus = buildWorkoutFocus(selectedWorkout)
			day.Notes = buildWorkoutNotes(primaryGoal, selectedWorkout, difficultyBias)
			day.Workouts = []aiPlannerDayWorkout{selectedWorkout}
		} else {
			day.DayType = db.AiPlanDayTypeRECOVERY
			day.Focus = "Recovery and consistency"
			day.Notes = buildRecoveryNotes(primaryGoal)
			day.Workouts = []aiPlannerDayWorkout{}
		}

		day.Meals = assignFoodsToMeals(day.Meals, foodCandidates, usageByFoodID)

		days = append(days, day)
	}

	title := buildPlanTitle(primaryGoal, adjustmentType)
	summary := fmt.Sprintf(
		"%d workout sessions across 7 days with %d kcal, %.0fg protein, %.0fg carbs, and %.0fg fat targets per day.",
		sessionCount,
		dailyTargets.Calories,
		dailyTargets.ProteinG,
		dailyTargets.CarbsG,
		dailyTargets.FatG,
	)

	return aiPlannerPlan{
		Title:           title,
		Summary:         summary,
		PrimaryGoal:     nullUserGoal(primaryGoal),
		SessionsPerWeek: sessionCount,
		DailyTargets:    dailyTargets,
		StartDate:       startDate,
		EndDate:         startDate.AddDate(0, 0, 6),
		Days:            days,
		AdjustmentType:  adjustmentType,
	}, nil
}

type generateAIPlanRequest struct {
	StartDate string `json:"start_date"`
}

type adjustAIPlanRequest struct {
	Adjustment string `json:"adjustment" binding:"required,oneof=easier harder fewer_sessions more_sessions"`
}

type aiPlanTargetsResponse struct {
	Calories int32   `json:"calories"`
	ProteinG float64 `json:"protein_g"`
	CarbsG   float64 `json:"carbs_g"`
	FatG     float64 `json:"fat_g"`
}

type aiPlanWorkoutResponse struct {
	ID             int32   `json:"id"`
	WorkoutID      int32   `json:"workout_id"`
	Title          string  `json:"title"`
	Category       *string `json:"category,omitempty"`
	Difficulty     *string `json:"difficulty,omitempty"`
	DurationMin    int32   `json:"duration_min"`
	CaloriesBurned int32   `json:"calories_burned"`
}

type aiPlanMealResponse struct {
	ID             int32   `json:"id"`
	MealTime       string  `json:"meal_time"`
	OrderNo        int32   `json:"order_no"`
	FoodID         *int32  `json:"food_id,omitempty"`
	FoodName       *string `json:"food_name,omitempty"`
	TargetCalories int32   `json:"target_calories"`
	TargetProteinG float64 `json:"target_protein_g"`
	TargetCarbsG   float64 `json:"target_carbs_g"`
	TargetFatG     float64 `json:"target_fat_g"`
}

type aiPlanDayResponse struct {
	ID        int32                   `json:"id"`
	DayNumber int32                   `json:"day_number"`
	Date      string                  `json:"date"`
	DayType   string                  `json:"day_type"`
	Focus     string                  `json:"focus"`
	Notes     string                  `json:"notes"`
	Targets   aiPlanTargetsResponse   `json:"targets"`
	Workouts  []aiPlanWorkoutResponse `json:"workouts"`
	Meals     []aiPlanMealResponse    `json:"meals"`
}

type aiPlanResponse struct {
	ID                 int32                 `json:"id"`
	UserID             int32                 `json:"user_id"`
	Title              string                `json:"title"`
	Summary            string                `json:"summary"`
	Status             string                `json:"status"`
	Source             string                `json:"source"`
	IsCurrent          bool                  `json:"is_current"`
	AdjustedFromPlanID *int32                `json:"adjusted_from_plan_id,omitempty"`
	AdjustmentType     *string               `json:"adjustment_type,omitempty"`
	PrimaryGoal        *string               `json:"primary_goal,omitempty"`
	SessionsPerWeek    int32                 `json:"sessions_per_week"`
	StartDate          string                `json:"start_date"`
	EndDate            string                `json:"end_date"`
	DailyTargets       aiPlanTargetsResponse `json:"daily_targets"`
	Days               []aiPlanDayResponse   `json:"days"`
	CreatedAt          time.Time             `json:"created_at"`
	UpdatedAt          time.Time             `json:"updated_at"`
}

type aiPlanPlannerContext struct {
	profile        db.User
	candidates     []aiPlannerWorkout
	foodCandidates map[db.MealTime][]aiPlannerFood
	startDate      time.Time
}

func (server *Server) GenerateAIPlan(ctx *gin.Context) {
	var req generateAIPlanRequest
	if err := ctx.ShouldBindJSON(&req); err != nil && !errors.Is(err, io.EOF) {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	startDate, err := server.resolvePlanStartDate(req.StartDate)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	plannerCtx, err := server.loadAIPlannerContext(ctx, payload.User.ID, startDate)
	if err != nil {
		server.writeAIPlanError(ctx, err)
		return
	}

	plan, err := server.aiPlanner().GeneratePlan(ctx, AIPlannerGenerateInput{
		Profile:        plannerCtx.profile,
		Candidates:     plannerCtx.candidates,
		FoodCandidates: plannerCtx.foodCandidates,
		StartDate:      plannerCtx.startDate,
	})
	if err != nil {
		server.writeAIPlanError(ctx, err)
		return
	}

	resp, err := server.persistAndLoadAIPlan(ctx, payload.User.ID, plan, sql.NullInt32{}, db.NullAiPlanAdjustmentType{})
	if err != nil {
		server.writeAIPlanError(ctx, err)
		return
	}

	ctx.JSON(http.StatusCreated, resp)
}

func (server *Server) GetCurrentAIPlan(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	plan, err := server.store.GetCurrentAIPlan(ctx, payload.User.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "current AI plan not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	resp, err := server.loadAIPlanResponse(ctx, plan)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, resp)
}

func (server *Server) GetAIPlanCalendar(ctx *gin.Context) {
	var uri struct {
		ID int32 `uri:"id" binding:"required,min=1"`
	}
	if err := ctx.ShouldBindUri(&uri); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	plan, err := server.store.GetAIPlanByIDForUser(ctx, db.GetAIPlanByIDForUserParams{
		ID:     uri.ID,
		UserID: payload.User.ID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "AI plan not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	resp, err := server.loadAIPlanResponse(ctx, plan)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, resp)
}

func (server *Server) AdjustAIPlan(ctx *gin.Context) {
	var uri struct {
		ID int32 `uri:"id" binding:"required,min=1"`
	}
	if err := ctx.ShouldBindUri(&uri); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	var req adjustAIPlanRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	currentPlan, err := server.store.GetAIPlanByIDForUser(ctx, db.GetAIPlanByIDForUserParams{
		ID:     uri.ID,
		UserID: payload.User.ID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "AI plan not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	adjustment := parseAIPlanAdjustment(req.Adjustment)
	plannerCtx, err := server.loadAIPlannerContext(ctx, payload.User.ID, dateOnly(server.aiPlannerNow()))
	if err != nil {
		server.writeAIPlanError(ctx, err)
		return
	}

	plan, err := server.aiPlanner().AdjustPlan(ctx, AIPlannerAdjustInput{
		AIPlannerGenerateInput: AIPlannerGenerateInput{
			Profile:        plannerCtx.profile,
			Candidates:     plannerCtx.candidates,
			FoodCandidates: plannerCtx.foodCandidates,
			StartDate:      plannerCtx.startDate,
		},
		CurrentPlan: currentPlan,
		Adjustment:  adjustment,
	})
	if err != nil {
		server.writeAIPlanError(ctx, err)
		return
	}

	resp, err := server.persistAndLoadAIPlan(
		ctx,
		payload.User.ID,
		plan,
		sql.NullInt32{Int32: currentPlan.ID, Valid: true},
		db.NullAiPlanAdjustmentType{AiPlanAdjustmentType: adjustment, Valid: true},
	)
	if err != nil {
		server.writeAIPlanError(ctx, err)
		return
	}

	ctx.JSON(http.StatusCreated, resp)
}

func (server *Server) aiPlanner() AIPlanner {
	if server.planner == nil {
		server.planner = NewRuleBasedAIPlanner(time.Now)
	}
	return server.planner
}

func (server *Server) aiPlannerNow() time.Time {
	if planner, ok := server.aiPlanner().(*RuleBasedAIPlanner); ok && planner.now != nil {
		return planner.now()
	}
	return time.Now()
}

func (server *Server) resolvePlanStartDate(raw string) (time.Time, error) {
	if strings.TrimSpace(raw) == "" {
		return dateOnly(server.aiPlannerNow()), nil
	}

	parsed, err := time.ParseInLocation("2006-01-02", raw, server.aiPlannerNow().Location())
	if err != nil {
		return time.Time{}, fmt.Errorf("start_date must use YYYY-MM-DD format")
	}
	return dateOnly(parsed), nil
}

func (server *Server) loadAIPlannerContext(ctx context.Context, userID int32, startDate time.Time) (aiPlanPlannerContext, error) {
	profile, err := server.store.GetUserById(ctx, userID)
	if err != nil {
		return aiPlanPlannerContext{}, err
	}

	workouts, err := server.store.ListAIPlanCandidateWorkouts(ctx, sql.NullInt32{Int32: userID, Valid: true})
	if err != nil {
		return aiPlanPlannerContext{}, err
	}
	if len(workouts) == 0 {
		return aiPlanPlannerContext{}, errAIPlanNoCandidateWorkouts
	}

	candidates := make([]aiPlannerWorkout, 0, len(workouts))
	for _, workout := range workouts {
		var createdFor *int32
		if workout.CreatedFor.Valid {
			createdForValue := workout.CreatedFor.Int32
			createdFor = &createdForValue
		}

		candidates = append(candidates, aiPlannerWorkout{
			ID:             workout.ID,
			Title:          workout.Title,
			Description:    workout.Description,
			Difficulty:     workout.Difficulty,
			Category:       workout.Category,
			DurationMin:    workout.DurationMin,
			CaloriesBurned: workout.CaloriesBurned,
			ImageURL:       workout.ImageUrl,
			CreatedBy:      workout.CreatedBy,
			CreatedFor:     createdFor,
			Published:      workout.Published,
		})
	}

	foodCandidates := server.loadAIPlanFoodCandidates(ctx)

	return aiPlanPlannerContext{
		profile:        profile,
		candidates:     candidates,
		foodCandidates: foodCandidates,
		startDate:      startDate,
	}, nil
}

func (server *Server) persistAndLoadAIPlan(
	ctx context.Context,
	userID int32,
	plan aiPlannerPlan,
	adjustedFrom sql.NullInt32,
	adjustmentType db.NullAiPlanAdjustmentType,
) (aiPlanResponse, error) {
	if err := server.validatePlanWorkoutIDs(ctx, userID, plan.Days); err != nil {
		return aiPlanResponse{}, err
	}

	var createdPlan db.AiPlan
	err := server.store.ExecTx(ctx, func(q db.Querier) error {
		if err := q.DeactivateCurrentAIPlans(ctx, userID); err != nil {
			return err
		}

		created, err := q.CreateAIPlan(ctx, db.CreateAIPlanParams{
			UserID:              userID,
			Title:               plan.Title,
			Summary:             plan.Summary,
			Status:              db.AiPlanStatusACTIVE,
			Source:              db.AiPlanSourceRULEBASED,
			IsCurrent:           true,
			AdjustedFromPlanID:  adjustedFrom,
			AdjustmentType:      adjustmentType,
			PrimaryGoal:         plan.PrimaryGoal,
			SessionsPerWeek:     plan.SessionsPerWeek,
			DailyTargetCalories: plan.DailyTargets.Calories,
			DailyTargetProteinG: plan.DailyTargets.ProteinG,
			DailyTargetCarbsG:   plan.DailyTargets.CarbsG,
			DailyTargetFatG:     plan.DailyTargets.FatG,
			StartDate:           plan.StartDate,
			EndDate:             plan.EndDate,
		})
		if err != nil {
			return err
		}
		createdPlan = created

		for _, day := range plan.Days {
			createdDay, err := q.CreateAIPlanDay(ctx, db.CreateAIPlanDayParams{
				PlanID:         created.ID,
				DayNumber:      day.DayNumber,
				DayDate:        day.Date,
				DayType:        day.DayType,
				Focus:          day.Focus,
				Notes:          day.Notes,
				TargetCalories: day.Targets.Calories,
				TargetProteinG: day.Targets.ProteinG,
				TargetCarbsG:   day.Targets.CarbsG,
				TargetFatG:     day.Targets.FatG,
			})
			if err != nil {
				return err
			}

			for _, workout := range day.Workouts {
				_, err = q.CreateAIPlanDayWorkout(ctx, db.CreateAIPlanDayWorkoutParams{
					DayID:                   createdDay.ID,
					WorkoutID:               workout.WorkoutID,
					OrderNo:                 1,
					WorkoutTitleSnapshot:    workout.Title,
					WorkoutCategorySnapshot: db.NullWorkoutCategory{WorkoutCategory: workout.Category, Valid: true},
					DifficultySnapshot:      db.NullDifficultyLevel{DifficultyLevel: workout.Difficulty, Valid: true},
					DurationMinSnapshot:     workout.DurationMin,
					CaloriesBurnedSnapshot:  workout.CaloriesBurned,
				})
				if err != nil {
					return err
				}
			}

			for _, meal := range day.Meals {
				var foodID sql.NullInt32
				if meal.FoodID != nil {
					foodID = sql.NullInt32{Int32: *meal.FoodID, Valid: true}
				}

				var foodName sql.NullString
				if meal.FoodName != nil {
					foodName = sql.NullString{String: *meal.FoodName, Valid: true}
				}

				_, err = q.CreateAIPlanDayMeal(ctx, db.CreateAIPlanDayMealParams{
					DayID:            createdDay.ID,
					MealTime:         meal.MealTime,
					OrderNo:          meal.OrderNo,
					FoodID:           foodID,
					FoodNameSnapshot: foodName,
					TargetCalories:   meal.TargetCalories,
					TargetProteinG:   meal.TargetProteinG,
					TargetCarbsG:     meal.TargetCarbsG,
					TargetFatG:       meal.TargetFatG,
				})
				if err != nil {
					return err
				}
			}
		}

		return nil
	})
	if err != nil {
		return aiPlanResponse{}, err
	}

	return server.loadAIPlanResponse(ctx, createdPlan)
}

func (server *Server) validatePlanWorkoutIDs(ctx context.Context, userID int32, days []aiPlannerDay) error {
	workoutIDs := uniqueWorkoutIDs(days)
	if len(workoutIDs) == 0 {
		return nil
	}

	rows, err := server.store.GetAIPlanWorkoutsByIDs(ctx, db.GetAIPlanWorkoutsByIDsParams{
		Ids:    workoutIDs,
		UserID: sql.NullInt32{Int32: userID, Valid: true},
	})
	if err != nil {
		return err
	}
	if len(rows) != len(workoutIDs) {
		return errAIPlanInvalidWorkoutIDs
	}
	return nil
}

func (server *Server) loadAIPlanResponse(ctx context.Context, plan db.AiPlan) (aiPlanResponse, error) {
	days, err := server.store.ListAIPlanDaysForPlan(ctx, plan.ID)
	if err != nil {
		return aiPlanResponse{}, err
	}

	workouts, err := server.store.ListAIPlanDayWorkoutsForPlan(ctx, plan.ID)
	if err != nil {
		return aiPlanResponse{}, err
	}

	meals, err := server.store.ListAIPlanDayMealsForPlan(ctx, plan.ID)
	if err != nil {
		return aiPlanResponse{}, err
	}

	workoutsByDay := make(map[int32][]aiPlanWorkoutResponse)
	for _, workout := range workouts {
		workoutsByDay[workout.DayID] = append(workoutsByDay[workout.DayID], aiPlanWorkoutResponse{
			ID:             workout.ID,
			WorkoutID:      workout.WorkoutID,
			Title:          workout.WorkoutTitleSnapshot,
			Category:       nullStringPtrFromWorkoutCategory(workout.WorkoutCategorySnapshot),
			Difficulty:     nullStringPtrFromDifficulty(workout.DifficultySnapshot),
			DurationMin:    workout.DurationMinSnapshot,
			CaloriesBurned: workout.CaloriesBurnedSnapshot,
		})
	}

	mealsByDay := make(map[int32][]aiPlanMealResponse)
	for _, meal := range meals {
		mealsByDay[meal.DayID] = append(mealsByDay[meal.DayID], aiPlanMealResponse{
			ID:             meal.ID,
			MealTime:       string(meal.MealTime),
			OrderNo:        meal.OrderNo,
			FoodID:         nullInt32Ptr(meal.FoodID),
			FoodName:       aiPlanNullStringPtr(meal.FoodNameSnapshot),
			TargetCalories: meal.TargetCalories,
			TargetProteinG: round1(meal.TargetProteinG),
			TargetCarbsG:   round1(meal.TargetCarbsG),
			TargetFatG:     round1(meal.TargetFatG),
		})
	}

	respDays := make([]aiPlanDayResponse, 0, len(days))
	for _, day := range days {
		dayWorkouts := workoutsByDay[day.ID]
		if dayWorkouts == nil {
			dayWorkouts = []aiPlanWorkoutResponse{}
		}
		dayMeals := mealsByDay[day.ID]
		if dayMeals == nil {
			dayMeals = []aiPlanMealResponse{}
		}

		respDays = append(respDays, aiPlanDayResponse{
			ID:        day.ID,
			DayNumber: day.DayNumber,
			Date:      formatDate(day.DayDate),
			DayType:   string(day.DayType),
			Focus:     day.Focus,
			Notes:     day.Notes,
			Targets: aiPlanTargetsResponse{
				Calories: day.TargetCalories,
				ProteinG: round1(day.TargetProteinG),
				CarbsG:   round1(day.TargetCarbsG),
				FatG:     round1(day.TargetFatG),
			},
			Workouts: dayWorkouts,
			Meals:    dayMeals,
		})
	}

	return aiPlanResponse{
		ID:                 plan.ID,
		UserID:             plan.UserID,
		Title:              plan.Title,
		Summary:            plan.Summary,
		Status:             string(plan.Status),
		Source:             string(plan.Source),
		IsCurrent:          plan.IsCurrent,
		AdjustedFromPlanID: nullInt32Ptr(plan.AdjustedFromPlanID),
		AdjustmentType:     nullAdjustmentPtr(plan.AdjustmentType),
		PrimaryGoal:        nullUserGoalPtr(plan.PrimaryGoal),
		SessionsPerWeek:    plan.SessionsPerWeek,
		StartDate:          formatDate(plan.StartDate),
		EndDate:            formatDate(plan.EndDate),
		DailyTargets: aiPlanTargetsResponse{
			Calories: plan.DailyTargetCalories,
			ProteinG: round1(plan.DailyTargetProteinG),
			CarbsG:   round1(plan.DailyTargetCarbsG),
			FatG:     round1(plan.DailyTargetFatG),
		},
		Days:      respDays,
		CreatedAt: plan.CreatedAt,
		UpdatedAt: plan.UpdatedAt,
	}, nil
}

func (server *Server) writeAIPlanError(ctx *gin.Context, err error) {
	switch {
	case errors.Is(err, errAIPlanNoCandidateWorkouts):
		ctx.JSON(http.StatusConflict, gin.H{"error": "no accessible workouts are available to generate a plan"})
	case errors.Is(err, errAIPlanInvalidWorkoutIDs):
		ctx.JSON(http.StatusUnprocessableEntity, gin.H{"error": "planner selected workout ids that are no longer valid"})
	default:
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
	}
}

func calculateDailyTargets(profile db.User, goal db.UserGoal) aiPlannerTargets {
	age := calculateAge(profile.DateOfBirth, time.Now())
	height := profile.HeightCm
	weight := profile.WeightKg

	bmr := 10*weight + 6.25*height - 5*float64(age)
	switch strings.ToLower(strings.TrimSpace(profile.Gender)) {
	case "male":
		bmr += 5
	case "female":
		bmr -= 161
	default:
		bmr -= 78
	}

	tdee := bmr * activityMultiplier(profile.ActiveType)
	switch goal {
	case db.UserGoalWEIGHTLOSS:
		tdee -= 350
	case db.UserGoalMUSCLEGAIN:
		tdee += 250
	case db.UserGoalINCREASESTRENGTH, db.UserGoalSPORTSPERFORMANCE:
		tdee += 125
	case db.UserGoalIMPROVEENDURANCE:
		tdee += 100
	}

	calories := int32(math.Round(math.Max(tdee, 1400)))
	proteinPerKg := 1.7
	fatShare := 0.28
	switch goal {
	case db.UserGoalWEIGHTLOSS:
		proteinPerKg = 2.0
		fatShare = 0.27
	case db.UserGoalMUSCLEGAIN, db.UserGoalINCREASESTRENGTH:
		proteinPerKg = 2.1
		fatShare = 0.26
	case db.UserGoalIMPROVEENDURANCE, db.UserGoalSPORTSPERFORMANCE:
		proteinPerKg = 1.8
		fatShare = 0.25
	}

	proteinG := weight * proteinPerKg
	fatG := (float64(calories) * fatShare) / 9
	carbsG := (float64(calories) - proteinG*4 - fatG*9) / 4
	if carbsG < 90 {
		carbsG = 90
	}

	return aiPlannerTargets{
		Calories: calories,
		ProteinG: round1(proteinG),
		CarbsG:   round1(carbsG),
		FatG:     round1(fatG),
	}
}

func buildMealsForTargets(targets aiPlannerTargets) []aiPlannerMeal {
	type mealShare struct {
		mealTime db.MealTime
		share    float64
	}

	shares := []mealShare{
		{mealTime: db.MealTimeBREAKFAST, share: 0.25},
		{mealTime: db.MealTimeLUNCH, share: 0.30},
		{mealTime: db.MealTimeDINNER, share: 0.30},
		{mealTime: db.MealTimeSNACK, share: 0.15},
	}

	meals := make([]aiPlannerMeal, 0, len(shares))
	for i, share := range shares {
		meals = append(meals, aiPlannerMeal{
			MealTime:       share.mealTime,
			OrderNo:        int32(i + 1),
			TargetCalories: int32(math.Round(float64(targets.Calories) * share.share)),
			TargetProteinG: round1(targets.ProteinG * share.share),
			TargetCarbsG:   round1(targets.CarbsG * share.share),
			TargetFatG:     round1(targets.FatG * share.share),
		})
	}

	return meals
}

var aiPlanMealLookupLabels = map[db.MealTime][]string{
	db.MealTimeBREAKFAST: {
		"oatmeal",
		"greek yogurt",
		"eggs",
		"overnight oats",
		"protein smoothie",
		"avocado toast",
	},
	db.MealTimeLUNCH: {
		"grilled chicken rice",
		"chicken salad",
		"turkey sandwich",
		"salmon rice bowl",
		"tofu rice bowl",
		"beef bowl",
	},
	db.MealTimeDINNER: {
		"salmon",
		"grilled chicken",
		"stir fry",
		"beef rice bowl",
		"tofu stir fry",
		"rice and vegetables",
	},
	db.MealTimeSNACK: {
		"banana",
		"apple",
		"nuts",
		"protein bar",
		"yogurt",
		"cottage cheese",
	},
}

func (server *Server) loadAIPlanFoodCandidates(ctx context.Context) map[db.MealTime][]aiPlannerFood {
	candidatesByMeal := make(map[db.MealTime][]aiPlannerFood, len(aiPlanMealLookupLabels))
	if server.foodLookup == nil {
		return candidatesByMeal
	}

	mealTimes := []db.MealTime{
		db.MealTimeBREAKFAST,
		db.MealTimeLUNCH,
		db.MealTimeDINNER,
		db.MealTimeSNACK,
	}

	for _, mealTime := range mealTimes {
		results, err := server.foodLookup.LookupFoods(ctx, aiPlanMealLookupLabels[mealTime], 18)
		if err != nil {
			log.Printf("ai plan food lookup skipped for %s: %v", mealTime, err)
			continue
		}
		candidatesByMeal[mealTime] = aiPlanFoodsFromLookup(results)
	}

	return candidatesByMeal
}

func aiPlanFoodsFromLookup(results []FoodLookupCandidate) []aiPlannerFood {
	items := make([]aiPlannerFood, 0, len(results))
	seen := make(map[int32]struct{}, len(results))
	for _, result := range results {
		food := result.Food
		if _, exists := seen[food.ID]; exists {
			continue
		}
		if !foodHasUsableNutrition(food) {
			continue
		}

		items = append(items, aiPlannerFood{
			ID:          food.ID,
			Name:        strings.TrimSpace(food.Name),
			Calories:    food.Calories.Float64,
			ProteinG:    food.ProteinG.Float64,
			CarbsG:      food.CarbsG.Float64,
			FatG:        food.FatG.Float64,
			LookupScore: result.RankScore,
		})
		seen[food.ID] = struct{}{}
	}
	if items == nil {
		return []aiPlannerFood{}
	}
	return items
}

func foodHasUsableNutrition(food db.Food) bool {
	return food.Calories.Valid &&
		food.ProteinG.Valid &&
		food.CarbsG.Valid &&
		food.FatG.Valid &&
		food.IsPublic.Valid &&
		food.IsPublic.Bool &&
		food.Calories.Float64 > 0
}

func assignFoodsToMeals(
	meals []aiPlannerMeal,
	foodCandidates map[db.MealTime][]aiPlannerFood,
	usageByFoodID map[int32]int,
) []aiPlannerMeal {
	if len(meals) == 0 {
		return []aiPlannerMeal{}
	}

	assigned := make([]aiPlannerMeal, len(meals))
	copy(assigned, meals)

	for i := range assigned {
		candidate := selectFoodCandidate(assigned[i], foodCandidates, usageByFoodID)
		if candidate == nil {
			continue
		}

		foodID := candidate.ID
		foodName := candidate.Name
		assigned[i].FoodID = &foodID
		assigned[i].FoodName = &foodName
		usageByFoodID[candidate.ID]++
	}

	return assigned
}

func selectFoodCandidate(
	meal aiPlannerMeal,
	foodCandidates map[db.MealTime][]aiPlannerFood,
	usageByFoodID map[int32]int,
) *aiPlannerFood {
	pool := foodCandidates[meal.MealTime]
	if len(pool) == 0 && meal.MealTime == db.MealTimeLUNCH {
		pool = foodCandidates[db.MealTimeDINNER]
	}
	if len(pool) == 0 && meal.MealTime == db.MealTimeDINNER {
		pool = foodCandidates[db.MealTimeLUNCH]
	}
	if len(pool) == 0 {
		return nil
	}

	var best *aiPlannerFood
	bestScore := math.Inf(-1)
	for i := range pool {
		score, ok := scoreFoodCandidateForMeal(meal, pool[i], usageByFoodID[pool[i].ID])
		if !ok {
			continue
		}
		if best == nil || score > bestScore || (score == bestScore && pool[i].ID < best.ID) {
			best = &pool[i]
			bestScore = score
		}
	}

	return best
}

func scoreFoodCandidateForMeal(meal aiPlannerMeal, candidate aiPlannerFood, usageCount int) (float64, bool) {
	targetCalories := math.Max(float64(meal.TargetCalories), 1)
	targetProtein := math.Max(meal.TargetProteinG, 1)
	targetCarbs := math.Max(meal.TargetCarbsG, 1)
	targetFat := math.Max(meal.TargetFatG, 1)

	switch meal.MealTime {
	case db.MealTimeBREAKFAST:
		if candidate.Calories > math.Max(targetCalories*1.75, 700) || candidate.CarbsG < 8 {
			return 0, false
		}
	case db.MealTimeLUNCH, db.MealTimeDINNER:
		if candidate.Calories < math.Min(targetCalories*0.45, 280) || candidate.ProteinG < 10 {
			return 0, false
		}
	case db.MealTimeSNACK:
		if candidate.Calories > math.Max(targetCalories*1.8, 360) {
			return 0, false
		}
	}

	score := candidate.LookupScore / 25
	score -= math.Abs(candidate.Calories-targetCalories) / targetCalories * 90
	score -= math.Abs(candidate.ProteinG-targetProtein) / targetProtein * 55
	score -= math.Abs(candidate.CarbsG-targetCarbs) / targetCarbs * 30
	score -= math.Abs(candidate.FatG-targetFat) / targetFat * 20

	switch meal.MealTime {
	case db.MealTimeBREAKFAST:
		if candidate.ProteinG >= 10 && candidate.CarbsG >= 15 {
			score += 12
		}
		if candidate.Calories <= targetCalories*1.15 {
			score += 8
		}
	case db.MealTimeLUNCH, db.MealTimeDINNER:
		if candidate.ProteinG >= 25 {
			score += 18
		}
		if candidate.Calories >= targetCalories*0.75 {
			score += 10
		}
	case db.MealTimeSNACK:
		if candidate.Calories <= targetCalories*1.1 {
			score += 18
		}
		if candidate.ProteinG >= 5 {
			score += 6
		}
	}

	score -= float64(usageCount) * 35
	if usageCount >= 2 {
		score -= 40
	}

	return score, true
}

func resolvePrimaryGoal(goals []db.UserGoal) db.UserGoal {
	if len(goals) == 0 {
		return db.UserGoalGENERALFITNESS
	}

	priority := map[db.UserGoal]int{
		db.UserGoalMUSCLEGAIN:          1,
		db.UserGoalINCREASESTRENGTH:    2,
		db.UserGoalWEIGHTLOSS:          3,
		db.UserGoalIMPROVEENDURANCE:    4,
		db.UserGoalSPORTSPERFORMANCE:   5,
		db.UserGoalGENERALFITNESS:      6,
		db.UserGoalFLEXIBILITY:         7,
		db.UserGoalBALANCEANDSTABILITY: 8,
		db.UserGoalSTRESSRELIEF:        9,
		db.UserGoalHEALTHMANAGEMENT:    10,
	}

	best := goals[0]
	bestRank := priorityValue(priority, best)
	for _, goal := range goals[1:] {
		if rank := priorityValue(priority, goal); rank < bestRank {
			best = goal
			bestRank = rank
		}
	}
	return best
}

func decideSessionCount(activeType db.ActiveType, goal db.UserGoal) int32 {
	base := int32(3)
	switch activeType {
	case db.ActiveTypeVERYACTIVE:
		base = 5
	case db.ActiveTypeMODERATELYACTIVE:
		base = 4
	case db.ActiveTypeLIGHTLYACTIVE:
		base = 3
	case db.ActiveTypeNOTVERYACTIVE:
		base = 2
	}

	switch goal {
	case db.UserGoalMUSCLEGAIN, db.UserGoalINCREASESTRENGTH, db.UserGoalIMPROVEENDURANCE, db.UserGoalSPORTSPERFORMANCE:
		base = maxInt32(base, 4)
	case db.UserGoalFLEXIBILITY, db.UserGoalSTRESSRELIEF, db.UserGoalBALANCEANDSTABILITY:
		base = minInt32(base, 3)
	}

	return clampInt32(base, 2, 6)
}

func decideBaseDifficulty(activeType db.ActiveType, goal db.UserGoal) db.DifficultyLevel {
	switch activeType {
	case db.ActiveTypeVERYACTIVE:
		if goal == db.UserGoalMUSCLEGAIN || goal == db.UserGoalINCREASESTRENGTH || goal == db.UserGoalSPORTSPERFORMANCE {
			return db.DifficultyLevelADVANCED
		}
		return db.DifficultyLevelINTERMEDIATE
	case db.ActiveTypeMODERATELYACTIVE:
		return db.DifficultyLevelINTERMEDIATE
	default:
		return db.DifficultyLevelBEGINNER
	}
}

func goalCategoryCycle(goal db.UserGoal) []db.WorkoutCategory {
	switch goal {
	case db.UserGoalMUSCLEGAIN, db.UserGoalINCREASESTRENGTH:
		return []db.WorkoutCategory{
			db.WorkoutCategorySTRENGTH,
			db.WorkoutCategoryHIIT,
			db.WorkoutCategorySTRENGTH,
			db.WorkoutCategoryMOBILITY,
			db.WorkoutCategorySTRENGTH,
			db.WorkoutCategoryCARDIO,
		}
	case db.UserGoalWEIGHTLOSS:
		return []db.WorkoutCategory{
			db.WorkoutCategoryHIIT,
			db.WorkoutCategoryCARDIO,
			db.WorkoutCategorySTRENGTH,
			db.WorkoutCategoryCARDIO,
			db.WorkoutCategoryHIIT,
			db.WorkoutCategoryMOBILITY,
		}
	case db.UserGoalIMPROVEENDURANCE, db.UserGoalSPORTSPERFORMANCE:
		return []db.WorkoutCategory{
			db.WorkoutCategoryCARDIO,
			db.WorkoutCategoryHIIT,
			db.WorkoutCategoryCARDIO,
			db.WorkoutCategorySTRENGTH,
			db.WorkoutCategoryCARDIO,
			db.WorkoutCategoryMOBILITY,
		}
	case db.UserGoalFLEXIBILITY, db.UserGoalSTRESSRELIEF, db.UserGoalBALANCEANDSTABILITY:
		return []db.WorkoutCategory{
			db.WorkoutCategoryYOGA,
			db.WorkoutCategoryMOBILITY,
			db.WorkoutCategoryPILATES,
			db.WorkoutCategoryYOGA,
		}
	default:
		return []db.WorkoutCategory{
			db.WorkoutCategorySTRENGTH,
			db.WorkoutCategoryCARDIO,
			db.WorkoutCategoryHIIT,
			db.WorkoutCategoryMOBILITY,
		}
	}
}

func sessionDayNumbers(sessionCount int32) []int32 {
	switch sessionCount {
	case 2:
		return []int32{2, 5}
	case 3:
		return []int32{1, 3, 5}
	case 4:
		return []int32{1, 3, 5, 7}
	case 5:
		return []int32{1, 2, 4, 5, 7}
	case 6:
		return []int32{1, 2, 3, 5, 6, 7}
	default:
		return []int32{1, 2, 3, 4, 5, 6, 7}
	}
}

func selectWorkoutCandidate(
	userID int32,
	candidates []aiPlannerWorkout,
	usageByWorkoutID map[int32]int,
	preferredCategory db.WorkoutCategory,
	preferredDifficulty db.DifficultyLevel,
	difficultyBias int,
) aiPlannerDayWorkout {
	best := candidates[0]
	bestScore := math.MinInt
	hasUsableTitles := false
	for _, candidate := range candidates {
		if !isLowQualityWorkoutTitle(candidate.Title) {
			hasUsableTitles = true
			break
		}
	}

	for _, candidate := range candidates {
		if hasUsableTitles && isLowQualityWorkoutTitle(candidate.Title) {
			continue
		}

		score := 0
		if candidate.Category == preferredCategory {
			score += 60
		} else if isCompatibleCategory(preferredCategory, candidate.Category) {
			score += 25
		}

		score += 30 - (difficultyDistance(candidate.Difficulty, preferredDifficulty) * 10)
		score -= usageByWorkoutID[candidate.ID] * 15
		score += workoutSourcePreferenceScore(userID, candidate)

		loadFactor := int(candidate.DurationMin/10) + int(candidate.CaloriesBurned/75)
		if difficultyBias > 0 {
			score += loadFactor
		}
		if difficultyBias < 0 {
			score -= loadFactor
		}

		if score > bestScore || (score == bestScore && candidate.ID < best.ID) {
			best = candidate
			bestScore = score
		}
	}

	return aiPlannerDayWorkout{
		WorkoutID:      best.ID,
		Title:          best.Title,
		Category:       best.Category,
		Difficulty:     best.Difficulty,
		DurationMin:    best.DurationMin,
		CaloriesBurned: best.CaloriesBurned,
	}
}

func workoutSourcePreferenceScore(userID int32, candidate aiPlannerWorkout) int {
	switch {
	case candidate.Published:
		return 35
	case candidate.CreatedFor != nil && *candidate.CreatedFor == userID && candidate.CreatedBy != userID:
		return 18
	case candidate.CreatedBy != userID:
		return 10
	default:
		return -12
	}
}

func isLowQualityWorkoutTitle(title string) bool {
	normalized := normalizePlannerLabel(title)
	if normalized == "" {
		return true
	}
	if len(strings.ReplaceAll(normalized, " ", "")) < 4 {
		return true
	}

	tokens := strings.Fields(normalized)
	if len(tokens) >= 2 {
		allSame := true
		for _, token := range tokens[1:] {
			if token != tokens[0] {
				allSame = false
				break
			}
		}
		if allSame {
			return true
		}
	}

	badPhrases := []string{"custom workout", "hehe", "heheh", "tiki taka", "test", "testing"}
	for _, phrase := range badPhrases {
		if normalized == phrase {
			return true
		}
	}

	for _, token := range tokens {
		if token == "test" || token == "testing" || token == "hehe" || token == "heheh" {
			return true
		}
	}

	return false
}

func normalizePlannerLabel(raw string) string {
	raw = strings.ToLower(strings.TrimSpace(raw))
	if raw == "" {
		return ""
	}

	var b strings.Builder
	b.Grow(len(raw))
	lastSpace := false
	for _, r := range raw {
		switch {
		case r >= 'a' && r <= 'z':
			b.WriteRune(r)
			lastSpace = false
		case r >= '0' && r <= '9':
			b.WriteRune(r)
			lastSpace = false
		default:
			if !lastSpace {
				b.WriteByte(' ')
				lastSpace = true
			}
		}
	}

	return strings.TrimSpace(b.String())
}

func isCompatibleCategory(preferred, actual db.WorkoutCategory) bool {
	compatibility := map[db.WorkoutCategory][]db.WorkoutCategory{
		db.WorkoutCategorySTRENGTH: {db.WorkoutCategoryHIIT, db.WorkoutCategoryPILATES},
		db.WorkoutCategoryCARDIO:   {db.WorkoutCategoryHIIT, db.WorkoutCategoryMOBILITY},
		db.WorkoutCategoryHIIT:     {db.WorkoutCategoryCARDIO, db.WorkoutCategorySTRENGTH},
		db.WorkoutCategoryYOGA:     {db.WorkoutCategoryMOBILITY, db.WorkoutCategoryPILATES},
		db.WorkoutCategoryMOBILITY: {db.WorkoutCategoryYOGA, db.WorkoutCategoryPILATES},
		db.WorkoutCategoryPILATES:  {db.WorkoutCategoryMOBILITY, db.WorkoutCategoryYOGA},
	}

	for _, candidate := range compatibility[preferred] {
		if candidate == actual {
			return true
		}
	}
	return false
}

func buildWorkoutFocus(workout aiPlannerDayWorkout) string {
	return fmt.Sprintf("%s session", titleCaseEnum(string(workout.Category)))
}

func buildWorkoutNotes(goal db.UserGoal, workout aiPlannerDayWorkout, difficultyBias int) string {
	intensity := "steady"
	switch {
	case difficultyBias > 0:
		intensity = "higher-intensity"
	case difficultyBias < 0:
		intensity = "lower-intensity"
	}

	return fmt.Sprintf(
		"%s for %s with %s pacing. Aim to complete the full %d-minute session.",
		workout.Title,
		strings.ToLower(goalDisplay(goal)),
		intensity,
		workout.DurationMin,
	)
}

func buildRecoveryNotes(goal db.UserGoal) string {
	return fmt.Sprintf(
		"Active recovery day to support %s. Prioritize walking, mobility, hydration, and sleep.",
		strings.ToLower(goalDisplay(goal)),
	)
}

func buildPlanTitle(goal db.UserGoal, adjustment db.NullAiPlanAdjustmentType) string {
	title := fmt.Sprintf("7-Day %s Plan", goalDisplay(goal))
	if adjustment.Valid {
		return fmt.Sprintf("%s (%s)", title, titleCaseEnum(string(adjustment.AiPlanAdjustmentType)))
	}
	return title
}

func parseAIPlanAdjustment(raw string) db.AiPlanAdjustmentType {
	switch raw {
	case "easier":
		return db.AiPlanAdjustmentTypeEASIER
	case "harder":
		return db.AiPlanAdjustmentTypeHARDER
	case "fewer_sessions":
		return db.AiPlanAdjustmentTypeFEWERSESSIONS
	default:
		return db.AiPlanAdjustmentTypeMORESESSIONS
	}
}

func uniqueWorkoutIDs(days []aiPlannerDay) []int32 {
	seen := make(map[int32]struct{})
	ids := make([]int32, 0)
	for _, day := range days {
		for _, workout := range day.Workouts {
			if _, ok := seen[workout.WorkoutID]; ok {
				continue
			}
			seen[workout.WorkoutID] = struct{}{}
			ids = append(ids, workout.WorkoutID)
		}
	}
	sort.Slice(ids, func(i, j int) bool { return ids[i] < ids[j] })
	return ids
}

func difficultyDistance(a, b db.DifficultyLevel) int {
	return absInt(difficultyIndex(a) - difficultyIndex(b))
}

func difficultyIndex(level db.DifficultyLevel) int {
	switch level {
	case db.DifficultyLevelBEGINNER:
		return 0
	case db.DifficultyLevelINTERMEDIATE:
		return 1
	default:
		return 2
	}
}

func shiftDifficulty(level db.DifficultyLevel, bias int) db.DifficultyLevel {
	index := clampInt(difficultyIndex(level)+bias, 0, 2)
	switch index {
	case 0:
		return db.DifficultyLevelBEGINNER
	case 1:
		return db.DifficultyLevelINTERMEDIATE
	default:
		return db.DifficultyLevelADVANCED
	}
}

func activityMultiplier(activeType db.ActiveType) float64 {
	switch activeType {
	case db.ActiveTypeVERYACTIVE:
		return 1.725
	case db.ActiveTypeMODERATELYACTIVE:
		return 1.55
	case db.ActiveTypeLIGHTLYACTIVE:
		return 1.375
	default:
		return 1.2
	}
}

func calculateAge(dateOfBirth, now time.Time) int {
	age := now.Year() - dateOfBirth.Year()
	if now.YearDay() < dateOfBirth.YearDay() {
		age--
	}
	if age < 18 {
		return 18
	}
	return age
}

func nullAdjustmentPtr(value db.NullAiPlanAdjustmentType) *string {
	if !value.Valid {
		return nil
	}
	text := string(value.AiPlanAdjustmentType)
	return &text
}

func nullUserGoalPtr(value db.NullUserGoal) *string {
	if !value.Valid {
		return nil
	}
	text := string(value.UserGoal)
	return &text
}

func aiPlanNullStringPtr(value sql.NullString) *string {
	if !value.Valid {
		return nil
	}
	text := value.String
	return &text
}

func nullInt32Ptr(value sql.NullInt32) *int32 {
	if !value.Valid {
		return nil
	}
	n := value.Int32
	return &n
}

func nullStringPtrFromWorkoutCategory(value db.NullWorkoutCategory) *string {
	if !value.Valid {
		return nil
	}
	text := string(value.WorkoutCategory)
	return &text
}

func nullStringPtrFromDifficulty(value db.NullDifficultyLevel) *string {
	if !value.Valid {
		return nil
	}
	text := string(value.DifficultyLevel)
	return &text
}

func nullUserGoal(goal db.UserGoal) db.NullUserGoal {
	return db.NullUserGoal{UserGoal: goal, Valid: true}
}

func dateOnly(t time.Time) time.Time {
	return time.Date(t.Year(), t.Month(), t.Day(), 0, 0, 0, 0, t.Location())
}

func formatDate(t time.Time) string {
	return t.Format("2006-01-02")
}

func round1(value float64) float64 {
	return math.Round(value*10) / 10
}

func goalDisplay(goal db.UserGoal) string {
	switch goal {
	case db.UserGoalWEIGHTLOSS:
		return "Weight Loss"
	case db.UserGoalMUSCLEGAIN:
		return "Muscle Gain"
	case db.UserGoalIMPROVEENDURANCE:
		return "Endurance"
	case db.UserGoalINCREASESTRENGTH:
		return "Strength"
	case db.UserGoalFLEXIBILITY:
		return "Flexibility"
	case db.UserGoalSTRESSRELIEF:
		return "Stress Relief"
	case db.UserGoalSPORTSPERFORMANCE:
		return "Sports Performance"
	case db.UserGoalHEALTHMANAGEMENT:
		return "Health Management"
	case db.UserGoalBALANCEANDSTABILITY:
		return "Balance and Stability"
	default:
		return "General Fitness"
	}
}

func titleCaseEnum(value string) string {
	parts := strings.Split(strings.ToLower(value), "_")
	for i, part := range parts {
		if part == "" {
			continue
		}
		parts[i] = strings.ToUpper(part[:1]) + part[1:]
	}
	return strings.Join(parts, " ")
}

func priorityValue(priority map[db.UserGoal]int, goal db.UserGoal) int {
	if value, ok := priority[goal]; ok {
		return value
	}
	return 99
}

func clampInt32(value, minValue, maxValue int32) int32 {
	if value < minValue {
		return minValue
	}
	if value > maxValue {
		return maxValue
	}
	return value
}

func clampInt(value, minValue, maxValue int) int {
	if value < minValue {
		return minValue
	}
	if value > maxValue {
		return maxValue
	}
	return value
}

func minInt32(a, b int32) int32 {
	if a < b {
		return a
	}
	return b
}

func maxInt32(a, b int32) int32 {
	if a > b {
		return a
	}
	return b
}

func absInt(value int) int {
	if value < 0 {
		return -value
	}
	return value
}
