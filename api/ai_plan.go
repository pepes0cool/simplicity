package api

import (
	"context"
	"database/sql"
	"encoding/json"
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
	errAIPlanNoTemplateExercises = errors.New("no exercise templates available for AI planning")
	errAIPlanInvalidWorkoutIDs   = errors.New("planner selected invalid workout ids")
)

const featureAIPlanGeneration = "ai_plan_generation"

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
	CurrentPlan       db.AiPlan
	CurrentWorkoutIDs []int32
	Adjustment        db.AiPlanAdjustmentType
}

type aiPlannerOverride struct {
	SessionsPerWeek int32
	DifficultyBias  int
	AdjustmentType  db.NullAiPlanAdjustmentType
	AvoidWorkoutIDs map[int32]struct{}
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

type aiPlannerProfileContext struct {
	Goal       db.UserGoal
	Gender     string
	Age        int
	ActiveType string
	Targets    aiPlannerTargets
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
	Description    string
	Category       db.WorkoutCategory
	Difficulty     db.DifficultyLevel
	DurationMin    int32
	CaloriesBurned int32
	Exercises      []db.ExerciseInput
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

	if len(input.CurrentWorkoutIDs) > 0 {
		override.AvoidWorkoutIDs = make(map[int32]struct{}, len(input.CurrentWorkoutIDs))
		for _, workoutID := range input.CurrentWorkoutIDs {
			if workoutID > 0 {
				override.AvoidWorkoutIDs[workoutID] = struct{}{}
			}
		}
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
	plannerContext := buildAIPlannerProfileContext(profile, primaryGoal, dailyTargets)
	workoutDays := sessionDayNumbers(sessionCount)
	workoutDaySet := make(map[int32]struct{}, len(workoutDays))
	for _, dayNumber := range workoutDays {
		workoutDaySet[dayNumber] = struct{}{}
	}

	categoryCycle := goalCategoryCycle(primaryGoal)
	avoidWorkoutIDs := map[int32]struct{}{}
	if override != nil && len(override.AvoidWorkoutIDs) > 0 {
		avoidWorkoutIDs = override.AvoidWorkoutIDs
	}
	foodUsage := newAIPlannerFoodUsage()
	workoutUsage := newAIPlannerWorkoutUsage(avoidWorkoutIDs)
	days := make([]aiPlannerDay, 0, 7)
	for dayNumber := int32(1); dayNumber <= 7; dayNumber++ {
		currentDate := startDate.AddDate(0, 0, int(dayNumber-1))
		day := aiPlannerDay{
			DayNumber: dayNumber,
			Date:      currentDate,
			Targets:   dailyTargets,
			Meals:     buildMealsForTargets(dailyTargets, plannerContext),
		}

		if _, ok := workoutDaySet[dayNumber]; ok {
			preferredCategory := categoryCycle[(int(dayNumber)-1)%len(categoryCycle)]
			selectedWorkout := selectWorkoutCandidate(profile.ID, candidates, workoutUsage, avoidWorkoutIDs, preferredCategory, baseDifficulty, primaryGoal, difficultyBias)
			workoutUsage.record(selectedWorkout)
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

		day.Meals = assignFoodsToMeals(day.DayNumber, day.Meals, foodCandidates, foodUsage, plannerContext)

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
	StartDate          string `json:"start_date"`
	Goal               string `json:"goal"`
	SessionsPerWeek    *int32 `json:"sessions_per_week" binding:"omitempty,min=2,max=6"`
	Experience         string `json:"experience"`
	Location           string `json:"location"`
	ArchiveCurrentPlan bool   `json:"archive_current_plan"`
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
	IsRecommended      bool                  `json:"is_recommended"`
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
	ArchivedAt         *time.Time            `json:"archived_at,omitempty"`
	ArchiveExpiresAt   *time.Time            `json:"archive_expires_at,omitempty"`
	ReplacedByPlanID   *int32                `json:"replaced_by_plan_id,omitempty"`
}

type aiPlanSummaryResponse struct {
	ID               int32      `json:"id"`
	Title            string     `json:"title"`
	Summary          string     `json:"summary"`
	Status           string     `json:"status"`
	Source           string     `json:"source"`
	IsCurrent        bool       `json:"is_current"`
	IsRecommended    bool       `json:"is_recommended"`
	PrimaryGoal      *string    `json:"primary_goal,omitempty"`
	SessionsPerWeek  int32      `json:"sessions_per_week"`
	StartDate        string     `json:"start_date"`
	EndDate          string     `json:"end_date"`
	CreatedAt        time.Time  `json:"created_at"`
	UpdatedAt        time.Time  `json:"updated_at"`
	ArchivedAt       *time.Time `json:"archived_at,omitempty"`
	ArchiveExpiresAt *time.Time `json:"archive_expires_at,omitempty"`
	ReplacedByPlanID *int32     `json:"replaced_by_plan_id,omitempty"`
}

type aiPlanPlannerContext struct {
	profile        db.User
	candidates     []aiPlannerWorkout
	foodCandidates map[db.MealTime][]aiPlannerFood
	startDate      time.Time
}

type PersonalizationInputContext struct {
	WeightKg                float64 `json:"weight_kg"`
	WeightTrend14dPct       float64 `json:"weight_trend_14d_pct"`
	AdherenceScoreNutrition float64 `json:"adherence_score_nutrition"`
	AdherenceScoreWorkouts  float64 `json:"adherence_score_workouts"`
	CurrentTDEE             float64 `json:"current_tdee"`
	WeighInCount14d         int     `json:"weigh_in_count_14d"`
}

type PersonalizationRuleEval struct {
	RuleName       string `json:"rule_name"`
	Status         string `json:"status"`
	Evidence       string `json:"evidence"`
	Recommendation string `json:"recommendation"`
}

type PersonalizationLogData struct {
	InputContext      PersonalizationInputContext `json:"input_context"`
	RuleEvaluations   []PersonalizationRuleEval   `json:"rule_evaluations"`
	OutputSuggestions []aiPlanOutputSuggestion    `json:"output_suggestions"`
}

type aiPlanOutputSuggestion struct {
	Type              string  `json:"type"`
	Title             string  `json:"title"`
	Summary           string  `json:"summary"`
	DailyCalories     int32   `json:"daily_calories"`
	DailyProteinG     float64 `json:"daily_protein_g"`
	DailyCarbsG       float64 `json:"daily_carbs_g"`
	DailyFatG         float64 `json:"daily_fat_g"`
	SessionsPerWeek   int32   `json:"sessions_per_week"`
	PlannedDayCount   int     `json:"planned_day_count"`
	AdjustmentApplied string  `json:"adjustment_applied,omitempty"`
}

// buildAIPlanPersonalizationLogData assembles the v1 personalization decision
// payload from the data available during plan generation.
//
// InputContext is populated with the real values we have today: the user's
// current weight and the TDEE used to seed the daily targets. Trend/adherence
// signals (weight trend, nutrition/workout adherence, weigh-in counts) require
// historical tracking that is not wired up yet, so they remain zero until those
// data sources land.
//
// RuleEvaluations carries a single baseline rule describing the goal-based
// target generation path, which is the only rule the rule-based planner applies
// in this phase.
func buildAIPlanPersonalizationLogData(
	profile db.User,
	plan aiPlannerPlan,
	adjustmentType db.NullAiPlanAdjustmentType,
) PersonalizationLogData {
	goal := db.UserGoalGENERALFITNESS
	if plan.PrimaryGoal.Valid {
		goal = plan.PrimaryGoal.UserGoal
	}

	inputContext := PersonalizationInputContext{
		WeightKg:    round1(profile.WeightKg),
		CurrentTDEE: round1(EstimateProfileTDEE(profile)),
	}

	ruleEvaluations := []PersonalizationRuleEval{
		{
			RuleName: "goal_based_target_generation",
			Status:   "applied",
			Evidence: fmt.Sprintf(
				"goal=%s sessions_per_week=%d daily_calories=%d planned_days=%d",
				goal,
				plan.SessionsPerWeek,
				plan.DailyTargets.Calories,
				len(plan.Days),
			),
			Recommendation: fmt.Sprintf(
				"Generated %d kcal/day targets across %d planned days for %s goal.",
				plan.DailyTargets.Calories,
				len(plan.Days),
				goalDisplay(goal),
			),
		},
	}

	outputSuggestion := aiPlanOutputSuggestion{
		Type:            "ai_plan",
		Title:           plan.Title,
		Summary:         plan.Summary,
		DailyCalories:   plan.DailyTargets.Calories,
		DailyProteinG:   plan.DailyTargets.ProteinG,
		DailyCarbsG:     plan.DailyTargets.CarbsG,
		DailyFatG:       plan.DailyTargets.FatG,
		SessionsPerWeek: plan.SessionsPerWeek,
		PlannedDayCount: len(plan.Days),
	}
	if adjustmentType.Valid {
		outputSuggestion.AdjustmentApplied = string(adjustmentType.AiPlanAdjustmentType)
	}

	return PersonalizationLogData{
		InputContext:      inputContext,
		RuleEvaluations:   ruleEvaluations,
		OutputSuggestions: []aiPlanOutputSuggestion{outputSuggestion},
	}
}

func logDecisionWithQuerier(ctx context.Context, q db.Querier, userID int32, planID *int32, trigger string, data PersonalizationLogData) error {
	jsonData, err := json.Marshal(data)
	if err != nil {
		return err
	}

	var planIDVal sql.NullInt32
	if planID != nil {
		planIDVal = sql.NullInt32{Int32: *planID, Valid: true}
	}

	_, err = q.CreatePersonalizationLog(ctx, db.CreatePersonalizationLogParams{
		UserID:       userID,
		PlanID:       planIDVal,
		TriggerType:  trigger,
		DecisionData: jsonData,
	})
	return err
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

	featureAccess, err := server.resolveFeatureAccessForUse(ctx, payload.User.ID, featureAIPlanGeneration)
	if err != nil {
		if errors.Is(err, errFeatureAccessDenied) {
			writeCatalogError(ctx, http.StatusForbidden, "FEATURE_ACCESS_REQUIRED", "AI plan generation requires Plus access, a temporary unlock, or available AI credits.")
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	startDate, err := server.resolvePlanStartDate(req.StartDate)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	plan, profile, err := server.generateBootstrapAIPlan(ctx, payload.User.ID, req, startDate)
	if err != nil {
		server.writeAIPlanError(ctx, err)
		return
	}

	resp, err := server.persistAndLoadAIPlan(
		ctx,
		payload.User.ID,
		profile,
		plan,
		sql.NullInt32{},
		db.NullAiPlanAdjustmentType{},
		featureAccess,
		req.ArchiveCurrentPlan,
	)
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

func (server *Server) ListAIPlans(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	plans, err := server.store.ListAIPlansForUser(ctx, payload.User.ID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	resp := make([]aiPlanSummaryResponse, 0, len(plans))
	for _, plan := range plans {
		resp = append(resp, aiPlanSummaryResponse{
			ID:               plan.ID,
			Title:            plan.Title,
			Summary:          plan.Summary,
			Status:           string(plan.Status),
			Source:           string(plan.Source),
			IsCurrent:        plan.IsCurrent,
			IsRecommended:    plan.IsRecommended,
			PrimaryGoal:      nullUserGoalPtr(plan.PrimaryGoal),
			SessionsPerWeek:  plan.SessionsPerWeek,
			StartDate:        formatDate(plan.StartDate),
			EndDate:          formatDate(plan.EndDate),
			CreatedAt:        plan.CreatedAt,
			UpdatedAt:        plan.UpdatedAt,
			ArchivedAt:       aiPlanNullTimePtr(plan.ArchivedAt),
			ArchiveExpiresAt: aiPlanNullTimePtr(plan.ArchiveExpiresAt),
			ReplacedByPlanID: nullInt32Ptr(plan.ReplacedByPlanID),
		})
	}

	ctx.JSON(http.StatusOK, gin.H{"plans": resp})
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

func (server *Server) SetCurrentAIPlan(ctx *gin.Context) {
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

	var selected db.AiPlan
	err = server.store.ExecTx(ctx, func(q db.Querier) error {
		if _, err := q.GetAIPlanByIDForUser(ctx, db.GetAIPlanByIDForUserParams{
			ID:     uri.ID,
			UserID: payload.User.ID,
		}); err != nil {
			return err
		}

		if err := q.DeactivateCurrentAIPlans(ctx, payload.User.ID); err != nil {
			return err
		}

		selected, err = q.MarkAIPlanCurrent(ctx, db.MarkAIPlanCurrentParams{
			ID:     uri.ID,
			UserID: payload.User.ID,
		})
		if err != nil {
			return err
		}
		return nil
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "AI plan not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	resp, err := server.loadAIPlanResponse(ctx, selected)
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

	featureAccess, err := server.resolveFeatureAccessForUse(ctx, payload.User.ID, featureAIPlanGeneration)
	if err != nil {
		if errors.Is(err, errFeatureAccessDenied) {
			writeCatalogError(ctx, http.StatusForbidden, "FEATURE_ACCESS_REQUIRED", "AI plan generation requires Plus access, a temporary unlock, or available AI credits.")
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	adjustment := parseAIPlanAdjustment(req.Adjustment)
	currentWorkouts, err := server.store.ListAIPlanDayWorkoutsForPlan(ctx, currentPlan.ID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if currentPlan.Source == db.AiPlanSourceRULEBASED {
		plan, profile, err := server.buildAdjustedBootstrapAIPlan(ctx, payload.User.ID, currentPlan, currentWorkouts, adjustment, dateOnly(server.aiPlannerNow()))
		if err != nil {
			server.writeAIPlanError(ctx, err)
			return
		}

		resp, err := server.persistAndLoadAIPlan(
			ctx,
			payload.User.ID,
			profile,
			plan,
			sql.NullInt32{Int32: currentPlan.ID, Valid: true},
			db.NullAiPlanAdjustmentType{AiPlanAdjustmentType: adjustment, Valid: true},
			featureAccess,
			false,
		)
		if err != nil {
			server.writeAIPlanError(ctx, err)
			return
		}

		ctx.JSON(http.StatusCreated, resp)
		return
	}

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
		CurrentPlan:       currentPlan,
		CurrentWorkoutIDs: extractReferencedWorkoutIDs(currentWorkouts),
		Adjustment:        adjustment,
	})
	if err != nil {
		server.writeAIPlanError(ctx, err)
		return
	}

	resp, err := server.persistAndLoadAIPlan(
		ctx,
		payload.User.ID,
		plannerCtx.profile,
		plan,
		sql.NullInt32{Int32: currentPlan.ID, Valid: true},
		db.NullAiPlanAdjustmentType{AiPlanAdjustmentType: adjustment, Valid: true},
		featureAccess,
		false,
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

	primaryGoal := resolvePrimaryGoal(profile.Goals)
	dailyTargets := calculateDailyTargets(profile, primaryGoal)
	foodCandidates := server.loadAIPlanFoodCandidates(ctx, buildAIPlannerProfileContext(profile, primaryGoal, dailyTargets))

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
	profile db.User,
	plan aiPlannerPlan,
	adjustedFrom sql.NullInt32,
	adjustmentType db.NullAiPlanAdjustmentType,
	featureAccess featureAccessDecision,
	archiveCurrentPlan bool,
) (aiPlanResponse, error) {
	materializedPlan, err := server.materializeGeneratedPlanWorkouts(ctx, userID, plan)
	if err != nil {
		return aiPlanResponse{}, err
	}
	plan = materializedPlan

	sanitizedDays, err := server.sanitizePlanWorkoutLinks(ctx, userID, plan.Days)
	if err != nil {
		return aiPlanResponse{}, err
	}
	plan.Days = sanitizedDays

	if err := server.validatePlanWorkoutIDs(ctx, userID, plan.Days); err != nil {
		return aiPlanResponse{}, err
	}

	var createdPlan db.AiPlan
	var replacedCurrentPlan bool
	err = server.store.ExecTx(ctx, func(q db.Querier) error {
		if err := consumeFeatureCreditInTx(ctx, q, featureAccess); err != nil {
			return err
		}

		if _, err := q.GetCurrentAIPlan(ctx, userID); err != nil {
			if !errors.Is(err, sql.ErrNoRows) {
				return err
			}
		} else {
			replacedCurrentPlan = true
		}

		if archiveCurrentPlan {
			if err := q.ArchiveCurrentAIPlans(ctx, userID); err != nil {
				return err
			}
		} else if err := q.DeactivateCurrentAIPlans(ctx, userID); err != nil {
			return err
		}
		if err := q.ClearRecommendedAIPlans(ctx, userID); err != nil {
			return err
		}

		created, err := q.CreateAIPlan(ctx, db.CreateAIPlanParams{
			UserID:              userID,
			Title:               plan.Title,
			Summary:             plan.Summary,
			Status:              db.AiPlanStatusACTIVE,
			Source:              db.AiPlanSourceRULEBASED,
			IsCurrent:           true,
			IsRecommended:       true,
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

		decisionData := buildAIPlanPersonalizationLogData(profile, plan, adjustmentType)
		triggerType := "initial_plan"
		if adjustmentType.Valid {
			triggerType = "manual_refresh"
		}
		planID := created.ID
		if err := logDecisionWithQuerier(ctx, q, userID, &planID, triggerType, decisionData); err != nil {
			return err
		}

		if archiveCurrentPlan {
			if err := q.LinkArchivedAIPlansToReplacement(ctx, db.LinkArchivedAIPlansToReplacementParams{
				ReplacementPlanID: sql.NullInt32{Int32: created.ID, Valid: true},
				UserID:            userID,
			}); err != nil {
				return err
			}
		}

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
				workoutID := sql.NullInt32{}
				if workout.WorkoutID > 0 {
					workoutID = sql.NullInt32{Int32: workout.WorkoutID, Valid: true}
				}

				_, err = q.CreateAIPlanDayWorkout(ctx, db.CreateAIPlanDayWorkoutParams{
					DayID:                   createdDay.ID,
					WorkoutID:               workoutID,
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

	resp, err := server.loadAIPlanResponse(ctx, createdPlan)
	if err != nil {
		return aiPlanResponse{}, err
	}
	if replacedCurrentPlan {
		server.notifyAIPlanUpdated(ctx, userID, createdPlan, archiveCurrentPlan)
	}

	return resp, nil
}

func (server *Server) sanitizePlanWorkoutLinks(
	ctx context.Context,
	userID int32,
	days []aiPlannerDay,
) ([]aiPlannerDay, error) {
	workoutIDs := uniqueWorkoutIDs(days)
	if len(workoutIDs) == 0 {
		return days, nil
	}

	rows, err := server.store.GetAIPlanWorkoutsByIDs(ctx, db.GetAIPlanWorkoutsByIDsParams{
		Ids:    workoutIDs,
		UserID: sql.NullInt32{Int32: userID, Valid: true},
	})
	if err != nil {
		return nil, err
	}

	valid := make(map[int32]struct{}, len(rows))
	for _, row := range rows {
		valid[row.ID] = struct{}{}
	}

	sanitized := make([]aiPlannerDay, len(days))
	copy(sanitized, days)
	for dayIdx := range sanitized {
		workouts := make([]aiPlannerDayWorkout, len(sanitized[dayIdx].Workouts))
		copy(workouts, sanitized[dayIdx].Workouts)
		sanitized[dayIdx].Workouts = workouts
		for workoutIdx := range sanitized[dayIdx].Workouts {
			workoutID := sanitized[dayIdx].Workouts[workoutIdx].WorkoutID
			if workoutID <= 0 {
				continue
			}
			if _, ok := valid[workoutID]; ok {
				continue
			}
			sanitized[dayIdx].Workouts[workoutIdx].WorkoutID = 0
		}
	}

	return sanitized, nil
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
		workoutID := int32(0)
		if workout.WorkoutID.Valid {
			workoutID = workout.WorkoutID.Int32
		}

		workoutsByDay[workout.DayID] = append(workoutsByDay[workout.DayID], aiPlanWorkoutResponse{
			ID:             workout.ID,
			WorkoutID:      workoutID,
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
		IsRecommended:      plan.IsRecommended,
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
		Days:             respDays,
		CreatedAt:        plan.CreatedAt,
		UpdatedAt:        plan.UpdatedAt,
		ArchivedAt:       aiPlanNullTimePtr(plan.ArchivedAt),
		ArchiveExpiresAt: aiPlanNullTimePtr(plan.ArchiveExpiresAt),
		ReplacedByPlanID: nullInt32Ptr(plan.ReplacedByPlanID),
	}, nil
}

func (server *Server) buildAdjustedBootstrapAIPlan(
	ctx context.Context,
	userID int32,
	currentPlan db.AiPlan,
	currentWorkouts []db.ListAIPlanDayWorkoutsForPlanRow,
	adjustment db.AiPlanAdjustmentType,
	startDate time.Time,
) (aiPlannerPlan, db.User, error) {
	profile, err := server.store.GetUserById(ctx, userID)
	if err != nil {
		return aiPlannerPlan{}, db.User{}, err
	}

	goal := resolvePrimaryGoal(profile.Goals)
	if currentPlan.PrimaryGoal.Valid {
		goal = currentPlan.PrimaryGoal.UserGoal
	}

	activeType := resolveBootstrapActiveType(profile.ActiveType)
	sessionCount := clampInt32(currentPlan.SessionsPerWeek, 3, 5)
	difficulty := deriveBootstrapDifficultyFromPlan(currentPlan, currentWorkouts, activeType, goal)

	switch adjustment {
	case db.AiPlanAdjustmentTypeEASIER:
		difficulty = shiftDifficulty(difficulty, -1)
	case db.AiPlanAdjustmentTypeHARDER:
		difficulty = shiftDifficulty(difficulty, 1)
	case db.AiPlanAdjustmentTypeFEWERSESSIONS:
		sessionCount = maxInt32(3, sessionCount-1)
	case db.AiPlanAdjustmentTypeMORESESSIONS:
		sessionCount = minInt32(5, sessionCount+1)
	}

	dailyTargets := calculateDailyTargets(profile, goal)
	plannerContext := buildAIPlannerProfileContext(profile, goal, dailyTargets)
	foodCandidates := server.loadAIPlanFoodCandidates(ctx, plannerContext)
	workoutSeeds, err := server.buildBootstrapWorkoutSeeds(
		ctx,
		goal,
		difficulty,
		"",
		sessionCount,
		dailyTargets,
		plannerContext,
	)
	if err != nil {
		return aiPlannerPlan{}, db.User{}, err
	}

	foodUsage := newAIPlannerFoodUsage()
	templates := bootstrapWeekTemplates(goal, sessionCount)
	days := make([]aiPlannerDay, 0, len(templates))
	workoutIdx := 0
	for dayIdx, template := range templates {
		day := aiPlannerDay{
			DayNumber: int32(dayIdx + 1),
			Date:      startDate.AddDate(0, 0, dayIdx),
			DayType:   template.DayType,
			Focus:     template.Focus,
			Notes:     template.Notes,
			Targets:   dailyTargets,
			Meals:     assignFoodsToMeals(int32(dayIdx+1), buildMealsForTargets(dailyTargets, plannerContext), foodCandidates, foodUsage, plannerContext),
			Workouts:  []aiPlannerDayWorkout{},
		}

		if template.DayType == db.AiPlanDayTypeWORKOUT && workoutIdx < len(workoutSeeds) {
			seed := workoutSeeds[workoutIdx]
			day.Workouts = []aiPlannerDayWorkout{seed}
			if day.Focus == "" {
				day.Focus = buildWorkoutFocus(seed)
			}
			if day.Notes == "" {
				day.Notes = buildWorkoutNotes(goal, seed, difficultyBiasForAdjustment(adjustment))
			}
			workoutIdx++
		}

		days = append(days, day)
	}

	adjustmentType := db.NullAiPlanAdjustmentType{
		AiPlanAdjustmentType: adjustment,
		Valid:                true,
	}
	return aiPlannerPlan{
		Title:           buildPlanTitle(goal, adjustmentType),
		Summary:         buildBootstrapSummary(sessionCount, dailyTargets),
		PrimaryGoal:     nullUserGoal(goal),
		SessionsPerWeek: sessionCount,
		DailyTargets:    dailyTargets,
		StartDate:       startDate,
		EndDate:         startDate.AddDate(0, 0, 6),
		Days:            days,
		AdjustmentType:  adjustmentType,
	}, profile, nil
}

func extractReferencedWorkoutIDs(rows []db.ListAIPlanDayWorkoutsForPlanRow) []int32 {
	ids := make([]int32, 0, len(rows))
	seen := make(map[int32]struct{}, len(rows))
	for _, row := range rows {
		if !row.WorkoutID.Valid || row.WorkoutID.Int32 <= 0 {
			continue
		}
		if _, exists := seen[row.WorkoutID.Int32]; exists {
			continue
		}
		seen[row.WorkoutID.Int32] = struct{}{}
		ids = append(ids, row.WorkoutID.Int32)
	}
	return ids
}

func deriveBootstrapDifficultyFromPlan(
	currentPlan db.AiPlan,
	currentWorkouts []db.ListAIPlanDayWorkoutsForPlanRow,
	activeType db.ActiveType,
	goal db.UserGoal,
) db.DifficultyLevel {
	counts := map[db.DifficultyLevel]int{}
	for _, workout := range currentWorkouts {
		if workout.DifficultySnapshot.Valid {
			counts[workout.DifficultySnapshot.DifficultyLevel]++
		}
	}

	bestDifficulty := db.DifficultyLevel("")
	bestCount := 0
	for difficulty, count := range counts {
		if count > bestCount {
			bestDifficulty = difficulty
			bestCount = count
		}
	}
	if bestCount > 0 {
		return bestDifficulty
	}

	return resolveBootstrapDifficulty(activeType, goal, "")
}

func difficultyBiasForAdjustment(adjustment db.AiPlanAdjustmentType) int {
	switch adjustment {
	case db.AiPlanAdjustmentTypeEASIER:
		return -1
	case db.AiPlanAdjustmentTypeHARDER:
		return 1
	default:
		return 0
	}
}

type bootstrapDayTemplate struct {
	DayType db.AiPlanDayType
	Focus   string
	Notes   string
}

func (server *Server) generateBootstrapAIPlan(
	ctx context.Context,
	userID int32,
	req generateAIPlanRequest,
	startDate time.Time,
) (aiPlannerPlan, db.User, error) {
	profile, err := server.store.GetUserById(ctx, userID)
	if err != nil {
		return aiPlannerPlan{}, db.User{}, err
	}

	goal := resolveBootstrapGoal(req.Goal, profile.Goals)
	activeType := resolveBootstrapActiveType(profile.ActiveType)
	sessionCount := resolveBootstrapSessionCount(activeType, req.SessionsPerWeek)
	difficulty := resolveBootstrapDifficulty(activeType, goal, req.Experience)
	dailyTargets := calculateDailyTargets(profile, goal)
	plannerContext := buildAIPlannerProfileContext(profile, goal, dailyTargets)
	foodCandidates := server.loadAIPlanFoodCandidates(ctx, plannerContext)

	workoutSeeds, err := server.buildBootstrapWorkoutSeeds(
		ctx,
		goal,
		difficulty,
		req.Location,
		sessionCount,
		dailyTargets,
		plannerContext,
	)
	if err != nil {
		return aiPlannerPlan{}, db.User{}, err
	}

	foodUsage := newAIPlannerFoodUsage()
	templates := bootstrapWeekTemplates(goal, sessionCount)
	days := make([]aiPlannerDay, 0, len(templates))
	workoutIdx := 0

	for dayIdx, template := range templates {
		day := aiPlannerDay{
			DayNumber: int32(dayIdx + 1),
			Date:      startDate.AddDate(0, 0, dayIdx),
			DayType:   template.DayType,
			Focus:     template.Focus,
			Notes:     template.Notes,
			Targets:   dailyTargets,
			Meals:     assignFoodsToMeals(int32(dayIdx+1), buildMealsForTargets(dailyTargets, plannerContext), foodCandidates, foodUsage, plannerContext),
			Workouts:  []aiPlannerDayWorkout{},
		}

		if template.DayType == db.AiPlanDayTypeWORKOUT && workoutIdx < len(workoutSeeds) {
			seed := workoutSeeds[workoutIdx]
			day.Workouts = []aiPlannerDayWorkout{seed}
			if day.Focus == "" {
				day.Focus = buildWorkoutFocus(seed)
			}
			if day.Notes == "" {
				day.Notes = buildWorkoutNotes(goal, seed, 0)
			}
			workoutIdx++
		}

		days = append(days, day)
	}

	return aiPlannerPlan{
		Title:           buildPlanTitle(goal, db.NullAiPlanAdjustmentType{}),
		Summary:         buildBootstrapSummary(sessionCount, dailyTargets),
		PrimaryGoal:     nullUserGoal(goal),
		SessionsPerWeek: sessionCount,
		DailyTargets:    dailyTargets,
		StartDate:       startDate,
		EndDate:         startDate.AddDate(0, 0, 6),
		Days:            days,
	}, profile, nil
}

func buildBootstrapSummary(sessionCount int32, dailyTargets aiPlannerTargets) string {
	return fmt.Sprintf(
		"%d workout days across 7 days with %d kcal, %.0fg protein, %.0fg carbs, and %.0fg fat targets per day.",
		sessionCount,
		dailyTargets.Calories,
		dailyTargets.ProteinG,
		dailyTargets.CarbsG,
		dailyTargets.FatG,
	)
}

func (server *Server) buildBootstrapWorkoutSeeds(
	ctx context.Context,
	goal db.UserGoal,
	difficulty db.DifficultyLevel,
	location string,
	sessionCount int32,
	targets aiPlannerTargets,
	plannerContext aiPlannerProfileContext,
) ([]aiPlannerDayWorkout, error) {
	categories := goalCategoryCycle(goal)
	seeds := make([]aiPlannerDayWorkout, 0, sessionCount)
	exerciseCursor := 0

	for i := int32(0); i < sessionCount; i++ {
		category := categories[int(i)%len(categories)]
		exercises, err := server.searchBootstrapExercisesForCategory(ctx, category, string(difficulty), sessionCount, plannerContext)
		if err != nil {
			return nil, err
		}

		selected, nextCursor := selectBootstrapExerciseWindow(exercises, exerciseCursor, 5)
		exerciseCursor = nextCursor
		if len(selected) == 0 {
			return nil, errAIPlanNoTemplateExercises
		}

		seeds = append(seeds, aiPlannerDayWorkout{
			Title:          buildBootstrapWorkoutTitle(goal, category, i+1),
			Description:    buildBootstrapWorkoutDescription(goal, category, location),
			Category:       category,
			Difficulty:     difficulty,
			DurationMin:    bootstrapWorkoutDuration(category, difficulty),
			CaloriesBurned: bootstrapWorkoutCalories(category, targets),
			Exercises:      buildBootstrapExerciseInputs(selected, difficulty),
		})
	}

	return seeds, nil
}

func (server *Server) materializeGeneratedPlanWorkouts(
	ctx context.Context,
	userID int32,
	plan aiPlannerPlan,
) (aiPlannerPlan, error) {
	for dayIdx := range plan.Days {
		for workoutIdx := range plan.Days[dayIdx].Workouts {
			workout := &plan.Days[dayIdx].Workouts[workoutIdx]
			if workout.WorkoutID > 0 || len(workout.Exercises) == 0 {
				continue
			}

			created, err := server.store.CreateWorkoutTx(ctx, db.CreateWorkoutRequest{
				Title:          workout.Title,
				Description:    workout.Description,
				Difficulty:     string(workout.Difficulty),
				Category:       string(workout.Category),
				DurationMin:    workout.DurationMin,
				CaloriesBurned: workout.CaloriesBurned,
				CreatedBy:      userID,
				CreatedFor:     sql.NullInt32{Int32: userID, Valid: true},
				Published:      false,
				Exercises:      workout.Exercises,
				ImageUrl:       "",
			})
			if err != nil {
				return plan, err
			}

			workout.WorkoutID = created.ID
		}
	}

	return plan, nil
}

func (server *Server) writeAIPlanError(ctx *gin.Context, err error) {
	switch {
	case errors.Is(err, errFeatureAccessDenied):
		writeCatalogError(ctx, http.StatusForbidden, "FEATURE_ACCESS_REQUIRED", "AI plan generation requires Plus access, a temporary unlock, or available AI credits.")
	case errors.Is(err, errAIPlanNoCandidateWorkouts):
		ctx.JSON(http.StatusConflict, gin.H{"error": "Your AI plan can't be adjusted right now because no accessible workouts are available. Create or restore a workout, then try again."})
	case errors.Is(err, errAIPlanNoTemplateExercises):
		ctx.JSON(http.StatusConflict, gin.H{"error": "Your AI plan can't be rebuilt right now because no workout templates are available."})
	case errors.Is(err, errAIPlanInvalidWorkoutIDs):
		ctx.JSON(http.StatusUnprocessableEntity, gin.H{"error": "Some workouts from this plan are no longer available. Try adjusting the plan again."})
	default:
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
	}
}

func calculateDailyTargets(profile db.User, goal db.UserGoal) aiPlannerTargets {
	targets := CalculateNutritionTargets(profile, goal)
	return aiPlannerTargets{
		Calories: targets.Calories,
		ProteinG: targets.ProteinG,
		CarbsG:   targets.CarbsG,
		FatG:     targets.FatG,
	}
}

func buildAIPlannerProfileContext(profile db.User, goal db.UserGoal, targets aiPlannerTargets) aiPlannerProfileContext {
	age := calculateAge(profile.DateOfBirth, time.Now())
	if age <= 0 {
		age = 28
	}
	return aiPlannerProfileContext{
		Goal:       goal,
		Gender:     strings.ToLower(strings.TrimSpace(profile.Gender)),
		Age:        age,
		ActiveType: strings.ToLower(strings.TrimSpace(string(profile.ActiveType))),
		Targets:    targets,
	}
}

func buildMealsForTargets(targets aiPlannerTargets, plannerContext aiPlannerProfileContext) []aiPlannerMeal {
	type mealShare struct {
		mealTime db.MealTime
		share    float64
	}

	shares := mealSharesForPlannerContext(plannerContext)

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

func mealSharesForPlannerContext(plannerContext aiPlannerProfileContext) []struct {
	mealTime db.MealTime
	share    float64
} {
	breakfastShare := 0.25
	lunchShare := 0.30
	dinnerShare := 0.30
	snackShare := 0.15

	switch plannerContext.Goal {
	case db.UserGoalWEIGHTLOSS:
		breakfastShare = 0.28
		lunchShare = 0.31
		dinnerShare = 0.28
		snackShare = 0.13
	case db.UserGoalMUSCLEGAIN, db.UserGoalINCREASESTRENGTH:
		breakfastShare = 0.24
		lunchShare = 0.31
		dinnerShare = 0.31
		snackShare = 0.14
	case db.UserGoalIMPROVEENDURANCE, db.UserGoalSPORTSPERFORMANCE:
		breakfastShare = 0.26
		lunchShare = 0.30
		dinnerShare = 0.29
		snackShare = 0.15
	}
	if strings.Contains(plannerContext.ActiveType, "very") || strings.Contains(plannerContext.ActiveType, "extra") {
		snackShare += 0.03
		dinnerShare -= 0.01
		lunchShare -= 0.02
	}
	if plannerContext.Age >= 50 {
		breakfastShare += 0.02
		dinnerShare -= 0.02
	}

	return []struct {
		mealTime db.MealTime
		share    float64
	}{
		{mealTime: db.MealTimeBREAKFAST, share: breakfastShare},
		{mealTime: db.MealTimeLUNCH, share: lunchShare},
		{mealTime: db.MealTimeDINNER, share: dinnerShare},
		{mealTime: db.MealTimeSNACK, share: snackShare},
	}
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

func aiPlanMealLookupLabelsForContext(mealTime db.MealTime, plannerContext aiPlannerProfileContext) []string {
	labels := append([]string{}, aiPlanMealLookupLabels[mealTime]...)

	switch plannerContext.Goal {
	case db.UserGoalWEIGHTLOSS:
		labels = append(labels, "lean protein", "high protein low calorie", "vegetable bowl", "low calorie meal")
	case db.UserGoalMUSCLEGAIN, db.UserGoalINCREASESTRENGTH:
		labels = append(labels, "high protein", "chicken rice", "beef rice", "protein meal")
	case db.UserGoalIMPROVEENDURANCE, db.UserGoalSPORTSPERFORMANCE:
		labels = append(labels, "rice bowl", "pasta", "potato", "banana")
	}
	if plannerContext.Age >= 45 {
		labels = append(labels, "fish", "yogurt", "oats", "vegetables")
	}
	if strings.Contains(plannerContext.ActiveType, "very") || strings.Contains(plannerContext.ActiveType, "extra") || strings.Contains(plannerContext.ActiveType, "active") {
		labels = append(labels, "recovery meal", "complex carbs", "protein smoothie")
	}
	if plannerContext.Gender == "female" {
		labels = append(labels, "greek yogurt", "salmon", "spinach", "tofu")
	}
	if plannerContext.Targets.ProteinG >= 140 {
		labels = append(labels, "chicken breast", "tuna", "egg", "cottage cheese")
	}
	return uniqueStrings(labels)
}

func uniqueStrings(values []string) []string {
	seen := make(map[string]struct{}, len(values))
	unique := make([]string, 0, len(values))
	for _, value := range values {
		cleaned := strings.ToLower(strings.TrimSpace(value))
		if cleaned == "" {
			continue
		}
		if _, exists := seen[cleaned]; exists {
			continue
		}
		seen[cleaned] = struct{}{}
		unique = append(unique, cleaned)
	}
	return unique
}

func (server *Server) loadAIPlanFoodCandidates(ctx context.Context, plannerContext aiPlannerProfileContext) map[db.MealTime][]aiPlannerFood {
	candidatesByMeal := make(map[db.MealTime][]aiPlannerFood, len(aiPlanMealLookupLabels))

	mealTimes := []db.MealTime{
		db.MealTimeBREAKFAST,
		db.MealTimeLUNCH,
		db.MealTimeDINNER,
		db.MealTimeSNACK,
	}

	for _, mealTime := range mealTimes {
		labels := aiPlanMealLookupLabelsForContext(mealTime, plannerContext)
		candidates := server.lookupAIPlanMealFoodsWithMeili(ctx, mealTime, labels, 48)
		if len(candidates) < 4 && server.foodLookup != nil {
			results, err := server.foodLookup.LookupFoods(ctx, labels, 48)
			if err != nil {
				log.Printf("ai plan food lookup skipped for %s: %v", mealTime, err)
			} else {
				candidates = mergeAIPlanFoodCandidates(candidates, aiPlanFoodsFromLookup(results))
			}
		}
		candidatesByMeal[mealTime] = candidates
	}

	return candidatesByMeal
}

func (server *Server) lookupAIPlanMealFoodsWithMeili(
	ctx context.Context,
	mealTime db.MealTime,
	labels []string,
	limit int,
) []aiPlannerFood {
	if server.meili == nil || strings.TrimSpace(server.meili.apiKey) == "" {
		return []aiPlannerFood{}
	}

	items := make([]aiPlannerFood, 0, limit)
	seenIDs := make(map[int32]struct{}, limit)
	seenNames := make(map[string]struct{}, limit)
	perLabelLimit := minInt(limit, 12)
	for _, label := range labels {
		if len(items) >= limit {
			break
		}
		result, err := server.meili.SearchFoods(ctx, label, "", perLabelLimit, 0)
		if err != nil {
			continue
		}
		for _, hit := range result.Hits {
			food := foodSearchItemFromMeili(hit)
			if food.ID <= 0 || food.Calories == nil || food.ProteinG == nil || food.CarbsG == nil || food.FatG == nil {
				continue
			}
			name := strings.TrimSpace(food.Name)
			nameKey := normalizedPlannerFoodName(name)
			if name == "" || nameKey == "" {
				continue
			}
			if _, exists := seenIDs[food.ID]; exists {
				continue
			}
			if _, exists := seenNames[nameKey]; exists {
				continue
			}

			items = append(items, aiPlannerFood{
				ID:          food.ID,
				Name:        name,
				Calories:    *food.Calories,
				ProteinG:    *food.ProteinG,
				CarbsG:      *food.CarbsG,
				FatG:        *food.FatG,
				LookupScore: float64(limit - len(items)),
			})
			seenIDs[food.ID] = struct{}{}
			seenNames[nameKey] = struct{}{}
			if len(items) >= limit {
				break
			}
		}
	}
	return items
}

func normalizedPlannerFoodName(name string) string {
	raw := strings.ToLower(strings.TrimSpace(name))
	if raw == "" {
		return ""
	}
	// Basic helper to strip hyphens, extra spaces, and common separators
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

func mergeAIPlanFoodCandidates(primary, fallback []aiPlannerFood) []aiPlannerFood {
	bestByName := make(map[string]aiPlannerFood, len(primary)+len(fallback))
	nameByID := make(map[int32]string, len(primary)+len(fallback))
	order := make([]string, 0, len(primary)+len(fallback))
	for _, item := range append(primary, fallback...) {
		name := strings.TrimSpace(item.Name)
		nameKey := normalizedPlannerFoodName(name)
		if item.ID <= 0 || name == "" || nameKey == "" {
			continue
		}

		if previousNameKey, exists := nameByID[item.ID]; exists && previousNameKey != nameKey {
			previous := bestByName[previousNameKey]
			if shouldPreferAIPlanFood(item, previous) {
				delete(bestByName, previousNameKey)
			} else {
				continue
			}
		}

		existing, exists := bestByName[nameKey]
		if !exists {
			order = append(order, nameKey)
			bestByName[nameKey] = item
			nameByID[item.ID] = nameKey
			continue
		}
		if shouldPreferAIPlanFood(item, existing) {
			bestByName[nameKey] = item
			nameByID[item.ID] = nameKey
		}
	}

	merged := make([]aiPlannerFood, 0, len(bestByName))
	for _, nameKey := range order {
		item, exists := bestByName[nameKey]
		if !exists {
			continue
		}
		merged = append(merged, item)
	}
	return merged
}

func shouldPreferAIPlanFood(candidate, existing aiPlannerFood) bool {
	if candidate.LookupScore != existing.LookupScore {
		return candidate.LookupScore > existing.LookupScore
	}
	return candidate.ID < existing.ID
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

type aiPlannerFoodUsage struct {
	byID                map[int32]int
	byName              map[string]int
	lastUsedDayByID     map[int32]int32
	lastUsedDayByName   map[string]int32
	mealSlotUsageByName map[db.MealTime]map[string]int
}

func newAIPlannerFoodUsage() *aiPlannerFoodUsage {
	return &aiPlannerFoodUsage{
		byID:                make(map[int32]int),
		byName:              make(map[string]int),
		lastUsedDayByID:     make(map[int32]int32),
		lastUsedDayByName:   make(map[string]int32),
		mealSlotUsageByName: make(map[db.MealTime]map[string]int),
	}
}

func (u *aiPlannerFoodUsage) record(dayNumber int32, mealTime db.MealTime, candidate aiPlannerFood) {
	if u == nil || candidate.ID <= 0 {
		return
	}
	nameKey := normalizedPlannerFoodName(candidate.Name)
	u.byID[candidate.ID]++
	u.lastUsedDayByID[candidate.ID] = dayNumber
	if nameKey != "" {
		u.byName[nameKey]++
		u.lastUsedDayByName[nameKey] = dayNumber
		if _, ok := u.mealSlotUsageByName[mealTime]; !ok {
			u.mealSlotUsageByName[mealTime] = make(map[string]int)
		}
		u.mealSlotUsageByName[mealTime][nameKey]++
	}
}

func assignFoodsToMeals(
	dayNumber int32,
	meals []aiPlannerMeal,
	foodCandidates map[db.MealTime][]aiPlannerFood,
	usage *aiPlannerFoodUsage,
	plannerContext aiPlannerProfileContext,
) []aiPlannerMeal {
	if len(meals) == 0 {
		return []aiPlannerMeal{}
	}

	assigned := make([]aiPlannerMeal, len(meals))
	copy(assigned, meals)

	for i := range assigned {
		candidate := selectFoodCandidate(dayNumber, assigned[i], foodCandidates, usage, plannerContext)
		if candidate == nil {
			continue
		}

		foodID := candidate.ID
		foodName := candidate.Name
		assigned[i].FoodID = &foodID
		assigned[i].FoodName = &foodName
		usage.record(dayNumber, assigned[i].MealTime, *candidate)
	}

	return assigned
}

func selectFoodCandidate(
	dayNumber int32,
	meal aiPlannerMeal,
	foodCandidates map[db.MealTime][]aiPlannerFood,
	usage *aiPlannerFoodUsage,
	plannerContext aiPlannerProfileContext,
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
		score, ok := scoreFoodCandidateForMeal(dayNumber, meal, pool[i], usage, plannerContext)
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

func scoreFoodCandidateForMeal(dayNumber int32, meal aiPlannerMeal, candidate aiPlannerFood, usage *aiPlannerFoodUsage, plannerContext aiPlannerProfileContext) (float64, bool) {
	targetCalories := math.Max(float64(meal.TargetCalories), 1)
	targetProtein := math.Max(meal.TargetProteinG, 1)
	targetCarbs := math.Max(meal.TargetCarbsG, 1)
	targetFat := math.Max(meal.TargetFatG, 1)
	nameKey := normalizedPlannerFoodName(candidate.Name)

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
		if candidate.FatG > targetFat*1.35 {
			score -= 12
		}
	case db.MealTimeLUNCH:
		if candidate.ProteinG >= 25 {
			score += 18
		}
		if candidate.Calories >= targetCalories*0.75 {
			score += 10
		}
	case db.MealTimeDINNER:
		if candidate.ProteinG >= 25 {
			score += 16
		}
		if plannerContext.Goal == db.UserGoalWEIGHTLOSS && candidate.Calories > targetCalories*1.15 {
			score -= 18
		}
	case db.MealTimeSNACK:
		if candidate.Calories <= targetCalories*1.1 {
			score += 18
		}
		if candidate.ProteinG >= 5 {
			score += 6
		}
	}

	if usage != nil {
		usageCount := usage.byID[candidate.ID]
		score -= float64(usageCount) * 35
		if usageCount >= 2 {
			score -= 40
		}
		if lastDay, ok := usage.lastUsedDayByID[candidate.ID]; ok {
			if dayNumber-lastDay <= 2 {
				score -= 95
			}
		}
		if nameKey != "" {
			score -= float64(usage.byName[nameKey]) * 24
			if lastDay, ok := usage.lastUsedDayByName[nameKey]; ok {
				if dayNumber-lastDay <= 2 {
					score -= 110
				}
			}
			if slotUsage, ok := usage.mealSlotUsageByName[meal.MealTime]; ok {
				score -= float64(slotUsage[nameKey]) * 32
			}
		}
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

type aiPlannerWorkoutUsage struct {
	byID            map[int32]int
	byTitle         map[string]int
	categoryCounts  map[db.WorkoutCategory]int
	lastCategory    db.WorkoutCategory
	hasLastCategory bool
}

func newAIPlannerWorkoutUsage(avoidWorkoutIDs map[int32]struct{}) *aiPlannerWorkoutUsage {
	usage := &aiPlannerWorkoutUsage{
		byID:           make(map[int32]int),
		byTitle:        make(map[string]int),
		categoryCounts: make(map[db.WorkoutCategory]int),
	}
	for workoutID := range avoidWorkoutIDs {
		usage.byID[workoutID] = 4
	}
	return usage
}

func (u *aiPlannerWorkoutUsage) record(workout aiPlannerDayWorkout) {
	if u == nil || workout.WorkoutID <= 0 {
		return
	}
	u.byID[workout.WorkoutID]++
	if titleKey := normalizePlannerLabel(workout.Title); titleKey != "" {
		u.byTitle[titleKey]++
	}
	u.categoryCounts[workout.Category]++
	u.lastCategory = workout.Category
	u.hasLastCategory = true
}

func selectWorkoutCandidate(
	userID int32,
	candidates []aiPlannerWorkout,
	usage *aiPlannerWorkoutUsage,
	avoidWorkoutIDs map[int32]struct{},
	preferredCategory db.WorkoutCategory,
	preferredDifficulty db.DifficultyLevel,
	goal db.UserGoal,
	difficultyBias int,
) aiPlannerDayWorkout {
	best := candidates[0]
	bestScore := math.MinInt
	hasUsableTitles := false
	hasAlternativeCandidate := false
	for _, candidate := range candidates {
		if !isLowQualityWorkoutTitle(candidate.Title) {
			hasUsableTitles = true
		}
		if _, shouldAvoid := avoidWorkoutIDs[candidate.ID]; !shouldAvoid {
			hasAlternativeCandidate = true
		}
	}

	for _, candidate := range candidates {
		if hasAlternativeCandidate {
			if _, shouldAvoid := avoidWorkoutIDs[candidate.ID]; shouldAvoid {
				continue
			}
		}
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
		if usage != nil {
			score -= usage.byID[candidate.ID] * 28
			if titleKey := normalizePlannerLabel(candidate.Title); titleKey != "" {
				score -= usage.byTitle[titleKey] * 20
			}
			score -= usage.categoryCounts[candidate.Category] * 12
			if usage.hasLastCategory && usage.lastCategory == candidate.Category {
				if goal == db.UserGoalMUSCLEGAIN || goal == db.UserGoalINCREASESTRENGTH {
					score -= 12
				} else {
					score -= 35
				}
			}
		}
		if isAITrackableWorkoutCandidate(candidate) {
			score += 8
		}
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
		Description:    best.Description,
		Category:       best.Category,
		Difficulty:     best.Difficulty,
		DurationMin:    best.DurationMin,
		CaloriesBurned: best.CaloriesBurned,
	}
}

func isAITrackableWorkoutCandidate(candidate aiPlannerWorkout) bool {
	text := normalizePlannerLabel(candidate.Title + " " + candidate.Description)
	if text == "" {
		return false
	}
	trackablePhrases := []string{"squat", "pushup", "push up", "bicep curl", "pullup", "pull up"}
	for _, phrase := range trackablePhrases {
		if strings.Contains(text, phrase) {
			return true
		}
	}
	return false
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
		"%s for %s with %s pacing, chosen to balance this week's %s rotation. Aim to complete the full %d-minute session.",
		workout.Title,
		strings.ToLower(goalDisplay(goal)),
		intensity,
		strings.ToLower(titleCaseEnum(string(workout.Category))),
		workout.DurationMin,
	)
}

func buildRecoveryNotes(goal db.UserGoal) string {
	return fmt.Sprintf(
		"Active recovery day to support %s. Prioritize walking, mobility, hydration, and sleep.",
		strings.ToLower(goalDisplay(goal)),
	)
}

func buildRestNotes(goal db.UserGoal) string {
	return fmt.Sprintf(
		"Complete rest day to support %s. Keep stress low and focus on sleep, hydration, and gentle movement only if it feels good.",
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

func resolveBootstrapGoal(raw string, fallback []db.UserGoal) db.UserGoal {
	switch strings.ToUpper(strings.TrimSpace(strings.ReplaceAll(raw, " ", "_"))) {
	case "WEIGHT_LOSS":
		return db.UserGoalWEIGHTLOSS
	case "MUSCLE_GAIN":
		return db.UserGoalMUSCLEGAIN
	case "GENERAL_FITNESS":
		return db.UserGoalGENERALFITNESS
	case "IMPROVE_ENDURANCE":
		return db.UserGoalIMPROVEENDURANCE
	case "INCREASE_STRENGTH":
		return db.UserGoalINCREASESTRENGTH
	case "SPORTS_PERFORMANCE":
		return db.UserGoalSPORTSPERFORMANCE
	default:
		return resolvePrimaryGoal(fallback)
	}
}

func resolveBootstrapActiveType(activeType db.ActiveType) db.ActiveType {
	switch activeType {
	case db.ActiveTypeNOTVERYACTIVE, db.ActiveTypeLIGHTLYACTIVE, db.ActiveTypeMODERATELYACTIVE, db.ActiveTypeVERYACTIVE:
		return activeType
	default:
		return db.ActiveTypeMODERATELYACTIVE
	}
}

func resolveBootstrapSessionCount(activeType db.ActiveType, requested *int32) int32 {
	if requested != nil {
		return clampInt32(*requested, 3, 5)
	}

	switch activeType {
	case db.ActiveTypeVERYACTIVE:
		return 5
	case db.ActiveTypeMODERATELYACTIVE:
		return 4
	default:
		return 3
	}
}

func resolveBootstrapDifficulty(
	activeType db.ActiveType,
	goal db.UserGoal,
	experience string,
) db.DifficultyLevel {
	base := decideBaseDifficulty(activeType, goal)
	switch strings.ToLower(strings.TrimSpace(experience)) {
	case "advanced":
		return shiftDifficulty(base, 1)
	case "beginner":
		return shiftDifficulty(base, -1)
	default:
		return base
	}
}

func bootstrapWeekTemplates(goal db.UserGoal, sessionCount int32) []bootstrapDayTemplate {
	switch sessionCount {
	case 5:
		return []bootstrapDayTemplate{
			{DayType: db.AiPlanDayTypeWORKOUT, Focus: "Primary lift day"},
			{DayType: db.AiPlanDayTypeWORKOUT, Focus: "Progressive volume day"},
			{DayType: db.AiPlanDayTypeRECOVERY, Focus: "Recovery and mobility", Notes: buildRecoveryNotes(goal)},
			{DayType: db.AiPlanDayTypeWORKOUT, Focus: "Mid-week performance day"},
			{DayType: db.AiPlanDayTypeREST, Focus: "Full rest", Notes: buildRestNotes(goal)},
			{DayType: db.AiPlanDayTypeWORKOUT, Focus: "Consistency day"},
			{DayType: db.AiPlanDayTypeWORKOUT, Focus: "Weekend finish"},
		}
	case 4:
		return []bootstrapDayTemplate{
			{DayType: db.AiPlanDayTypeWORKOUT, Focus: "Primary lift day"},
			{DayType: db.AiPlanDayTypeRECOVERY, Focus: "Recovery and mobility", Notes: buildRecoveryNotes(goal)},
			{DayType: db.AiPlanDayTypeWORKOUT, Focus: "Mid-week session"},
			{DayType: db.AiPlanDayTypeREST, Focus: "Full rest", Notes: buildRestNotes(goal)},
			{DayType: db.AiPlanDayTypeWORKOUT, Focus: "Performance day"},
			{DayType: db.AiPlanDayTypeRECOVERY, Focus: "Recovery and mobility", Notes: buildRecoveryNotes(goal)},
			{DayType: db.AiPlanDayTypeWORKOUT, Focus: "Weekend finish"},
		}
	default:
		return []bootstrapDayTemplate{
			{DayType: db.AiPlanDayTypeWORKOUT, Focus: "Primary workout day"},
			{DayType: db.AiPlanDayTypeRECOVERY, Focus: "Recovery and mobility", Notes: buildRecoveryNotes(goal)},
			{DayType: db.AiPlanDayTypeWORKOUT, Focus: "Mid-week session"},
			{DayType: db.AiPlanDayTypeREST, Focus: "Full rest", Notes: buildRestNotes(goal)},
			{DayType: db.AiPlanDayTypeWORKOUT, Focus: "Weekend anchor"},
			{DayType: db.AiPlanDayTypeRECOVERY, Focus: "Recovery and mobility", Notes: buildRecoveryNotes(goal)},
			{DayType: db.AiPlanDayTypeREST, Focus: "Full rest", Notes: buildRestNotes(goal)},
		}
	}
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

func (server *Server) searchBootstrapExercisesForCategory(
	ctx context.Context,
	category db.WorkoutCategory,
	difficulty string,
	sessionCount int32,
	plannerContext aiPlannerProfileContext,
) ([]exerciseCandidate, error) {
	limit := 24
	if sessionCount >= 5 {
		limit = 36
	}

	candidates := make([]exerciseCandidate, 0, limit)
	if server.meili != nil && strings.TrimSpace(server.meili.apiKey) != "" {
		result, err := server.meili.SearchExercises(ctx, "", strings.ToLower(string(category)), limit, 0)
		if err == nil {
			hits := filterExerciseSearchHits(result.Hits, "", strings.ToUpper(strings.TrimSpace(difficulty)), "")
			for _, hit := range hits {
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
		}
	}

	if len(candidates) < 5 {
		rows, err := server.store.ListExercises(ctx, db.ListExercisesParams{
			Query:     nullableSearchFilter(""),
			Category:  nullableSearchFilter(strings.ToLower(string(category))),
			Equipment: nullableSearchFilter(""),
			Level:     nullableSearchFilter(strings.ToUpper(strings.TrimSpace(difficulty))),
			Muscle:    nullableSearchFilter(""),
			Limit:     int64(limit),
			Offset:    0,
		})
		if err == nil {
			for _, row := range rows {
				candidates = append(candidates, exerciseCandidateFromDB(row))
			}
		}
	}

	candidates = orderBootstrapExercisesForProfile(uniqueExerciseCandidates(candidates), plannerContext)
	if len(candidates) == 0 && category != db.WorkoutCategorySTRENGTH {
		return server.searchBootstrapExercisesForCategory(ctx, db.WorkoutCategorySTRENGTH, difficulty, sessionCount, plannerContext)
	}
	if len(candidates) == 0 {
		return nil, errAIPlanNoCandidateWorkouts
	}
	return candidates, nil
}

func orderBootstrapExercisesForProfile(candidates []exerciseCandidate, plannerContext aiPlannerProfileContext) []exerciseCandidate {
	ordered := make([]exerciseCandidate, len(candidates))
	copy(ordered, candidates)
	sort.SliceStable(ordered, func(i, j int) bool {
		left := bootstrapExerciseProfileScore(ordered[i], plannerContext)
		right := bootstrapExerciseProfileScore(ordered[j], plannerContext)
		if left == right {
			return ordered[i].ID < ordered[j].ID
		}
		return left > right
	})
	return ordered
}

func bootstrapExerciseProfileScore(candidate exerciseCandidate, plannerContext aiPlannerProfileContext) float64 {
	score := 0.0
	level := strings.ToUpper(strings.TrimSpace(candidate.Level))
	equipment := strings.ToLower(strings.TrimSpace(candidate.Equipment))
	name := strings.ToLower(strings.TrimSpace(candidate.Name))

	if plannerContext.Age >= 50 {
		if strings.Contains(name, "mobility") || strings.Contains(name, "walk") || strings.Contains(name, "cycle") {
			score += 12
		}
		if equipment == "barbell" || equipment == "kettlebell" {
			score -= 6
		}
	}

	if strings.Contains(plannerContext.ActiveType, "sedentary") || strings.Contains(plannerContext.ActiveType, "light") {
		if level == "BEGINNER" {
			score += 10
		}
		if strings.Contains(name, "jump") || strings.Contains(name, "burpee") {
			score -= 8
		}
	}

	if strings.Contains(plannerContext.ActiveType, "very") || strings.Contains(plannerContext.ActiveType, "extra") || strings.Contains(plannerContext.ActiveType, "active") {
		if level == "INTERMEDIATE" || level == "ADVANCED" {
			score += 8
		}
		if equipment == "bodyweight" {
			score -= 2
		}
	}

	switch plannerContext.Goal {
	case db.UserGoalWEIGHTLOSS:
		if strings.Contains(name, "circuit") || strings.Contains(name, "interval") {
			score += 6
		}
	case db.UserGoalMUSCLEGAIN, db.UserGoalINCREASESTRENGTH:
		if equipment == "barbell" || equipment == "dumbbell" || strings.Contains(name, "press") || strings.Contains(name, "squat") {
			score += 7
		}
	case db.UserGoalIMPROVEENDURANCE, db.UserGoalSPORTSPERFORMANCE:
		if strings.Contains(name, "run") || strings.Contains(name, "row") || strings.Contains(name, "bike") {
			score += 7
		}
	}

	return score
}

func selectBootstrapExerciseWindow(
	exercises []exerciseCandidate,
	cursor int,
	count int,
) ([]exerciseCandidate, int) {
	if len(exercises) == 0 || count <= 0 {
		return []exerciseCandidate{}, cursor
	}

	ordered := selectWorkoutExercises(exercises, len(exercises))
	selected := make([]exerciseCandidate, 0, minInt(count, len(ordered)))
	seen := make(map[string]struct{}, count)
	for offset := 0; offset < len(ordered) && len(selected) < count; offset++ {
		candidate := ordered[(cursor+offset)%len(ordered)]
		if _, exists := seen[candidate.ID]; exists {
			continue
		}
		seen[candidate.ID] = struct{}{}
		selected = append(selected, candidate)
	}

	return selected, (cursor + len(selected)) % len(ordered)
}

func buildBootstrapExerciseInputs(
	exercises []exerciseCandidate,
	difficulty db.DifficultyLevel,
) []db.ExerciseInput {
	restSeconds := restSecondsForDifficulty(string(difficulty))
	inputs := make([]db.ExerciseInput, 0, len(exercises))
	for i, exercise := range exercises {
		reps := int32(10)
		minReps := int32(8)
		maxReps := int32(12)
		if strings.EqualFold(exercise.Category, "cardio") || strings.EqualFold(exercise.Category, "mobility") {
			reps = 12
			minReps = 10
			maxReps = 15
		}

		inputs = append(inputs, db.ExerciseInput{
			ExerciseID:  exercise.ID,
			OrderNo:     int32(i + 1),
			Sets:        3,
			Reps:        reps,
			MinReps:     minReps,
			MaxReps:     maxReps,
			RestSeconds: restSeconds,
			Tempo:       "2-0-2",
			Unilateral:  false,
		})
	}
	return inputs
}

func buildBootstrapWorkoutTitle(goal db.UserGoal, category db.WorkoutCategory, ordinal int32) string {
	switch category {
	case db.WorkoutCategoryCARDIO:
		return fmt.Sprintf("%s Conditioning Session %d", goalDisplay(goal), ordinal)
	case db.WorkoutCategoryHIIT:
		return fmt.Sprintf("%s HIIT Session %d", goalDisplay(goal), ordinal)
	case db.WorkoutCategoryMOBILITY, db.WorkoutCategoryYOGA, db.WorkoutCategoryPILATES:
		return fmt.Sprintf("%s Recovery Flow %d", goalDisplay(goal), ordinal)
	default:
		return fmt.Sprintf("%s Strength Session %d", goalDisplay(goal), ordinal)
	}
}

func buildBootstrapWorkoutDescription(goal db.UserGoal, category db.WorkoutCategory, location string) string {
	location = strings.TrimSpace(location)
	if location == "" {
		location = "your available setup"
	} else {
		location = strings.ToLower(location)
	}

	return fmt.Sprintf(
		"Bootstrap %s workout built from exercise search data for %s. Use %s and keep quality high across the full session.",
		strings.ToLower(string(category)),
		strings.ToLower(goalDisplay(goal)),
		location,
	)
}

func bootstrapWorkoutDuration(category db.WorkoutCategory, difficulty db.DifficultyLevel) int32 {
	base := int32(40)
	switch category {
	case db.WorkoutCategoryCARDIO, db.WorkoutCategoryHIIT:
		base = 32
	case db.WorkoutCategoryMOBILITY, db.WorkoutCategoryYOGA, db.WorkoutCategoryPILATES:
		base = 28
	}

	switch difficulty {
	case db.DifficultyLevelADVANCED:
		base += 10
	case db.DifficultyLevelINTERMEDIATE:
		base += 5
	}

	return base
}

func bootstrapWorkoutCalories(category db.WorkoutCategory, targets aiPlannerTargets) int32 {
	multiplier := 0.10
	switch category {
	case db.WorkoutCategoryHIIT:
		multiplier = 0.16
	case db.WorkoutCategoryCARDIO:
		multiplier = 0.14
	case db.WorkoutCategoryMOBILITY, db.WorkoutCategoryYOGA, db.WorkoutCategoryPILATES:
		multiplier = 0.06
	}

	return int32(math.Round(math.Max(140, float64(targets.Calories)*multiplier)))
}

func uniqueWorkoutIDs(days []aiPlannerDay) []int32 {
	seen := make(map[int32]struct{})
	ids := make([]int32, 0)
	for _, day := range days {
		for _, workout := range day.Workouts {
			if workout.WorkoutID <= 0 {
				continue
			}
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

func aiPlanNullTimePtr(value sql.NullTime) *time.Time {
	if !value.Valid {
		return nil
	}
	t := value.Time
	return &t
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

func minInt(a, b int) int {
	if a < b {
		return a
	}
	return b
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
