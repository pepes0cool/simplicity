package api

import (
	"database/sql"
	"math"
	"net/http"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type mealPlanMeal struct {
	MealTime string      `json:"meal_time"`
	Food     foodSummary `json:"food"`
}

type mealPlanDay struct {
	Day   int            `json:"day"`
	Meals []mealPlanMeal `json:"meals"`
}

type foodSummary struct {
	ID       int32   `json:"id"`
	Name     string  `json:"name"`
	ImageUrl string  `json:"image_url"`
	Category string  `json:"category"`
	Calories float64 `json:"calories"`
	ProteinG float64 `json:"protein_g"`
	CarbsG   float64 `json:"carbs_g"`
	FatG     float64 `json:"fat_g"`
}

// RecommendWeeklyMealPlan godoc
// @Summary      Recommend weekly meal plan
// @Description  Returns a personalized meal plan for the next N days based on profile and preferences
// @Tags         Recommendations
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        days          query     int  false  "Number of days (default: 7, max: 14)"
// @Param        include_snack query     bool false  "Include snack meals"
// @Success      200  {object}  ResponseAPI "Weekly meal plan"
// @Failure      401  {object}  documentModel.ErrorUnauthorized "Unauthorized"
// @Failure      500  {object}  documentModel.ErrorServer "Server error"
// @Router       /api/recommendations/meal-plan/weekly [get]
func (server *Server) RecommendWeeklyMealPlan(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	user, err := server.store.GetUserById(ctx, payload.User.ID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	prefs, prefsErr := server.store.GetUserPreferences(ctx, user.ID)
	if prefsErr != nil && prefsErr != sql.ErrNoRows {
		ctx.JSON(http.StatusInternalServerError, errorResponse(prefsErr))
		return
	}

	targetCalories := calculateTargetCalories(user, prefs, prefsErr == nil)
	days := parseIntDefault(ctx.Query("days"), 7)
	if days > 14 {
		days = 14
	}
	includeSnack := strings.EqualFold(strings.TrimSpace(ctx.Query("include_snack")), "true")

	mealTimes := []db.MealTime{db.MealTimeBREAKFAST, db.MealTimeLUNCH, db.MealTimeDINNER}
	if includeSnack {
		mealTimes = append(mealTimes, db.MealTimeSNACK)
	}

	ratios := mealRatios(includeSnack)
	avoidTerms := append([]string{}, prefs.Allergies...)
	avoidTerms = append(avoidTerms, prefs.Dislikes...)

	usedFoods := map[int32]bool{}
	planDays := make([]mealPlanDay, 0, days)
	planItems := make([]db.WeeklyMealPlanItem, 0, days*len(mealTimes))

	for day := 1; day <= days; day++ {
		dayMeals := make([]mealPlanMeal, 0, len(mealTimes))
		for idx, mealTime := range mealTimes {
			ratio := ratios[mealTime]
			minCalories := float64(targetCalories) * ratio * 0.8
			maxCalories := float64(targetCalories) * ratio * 1.2

			foods, err := server.store.ListFoodsByCalories(ctx, db.ListFoodsByCaloriesParams{
				MinCalories: minCalories,
				MaxCalories: maxCalories,
				Limit:       50,
			})
			if err != nil {
				ctx.JSON(http.StatusInternalServerError, errorResponse(err))
				return
			}

			food, ok := pickFood(foods, usedFoods, avoidTerms)
			if !ok {
				continue
			}
			usedFoods[food.ID] = true
			dayMeals = append(dayMeals, mealPlanMeal{
				MealTime: string(mealTime),
				Food:     toFoodSummary(food),
			})
			planItems = append(planItems, db.WeeklyMealPlanItem{
				FoodID:   food.ID,
				Day:      int32(day),
				MealTime: mealTime,
				OrderNo:  int32(idx + 1),
			})
		}
		planDays = append(planDays, mealPlanDay{Day: day, Meals: dayMeals})
	}

	mealPlanTitle := "Weekly meal plan"
	mealPlanDesc := "Auto-generated meal plan"
	mealTags := []db.DietType{}
	if prefsErr == nil && prefs.DietType != "" && prefs.DietType != db.DietTypeNONE {
		mealTags = []db.DietType{prefs.DietType}
	}
	mealPlanID, err := server.store.SaveWeeklyMealPlan(ctx, db.SaveWeeklyMealPlanParams{
		CreatorID:     user.ID,
		Title:         mealPlanTitle,
		Description:   mealPlanDesc,
		TotalCalories: int32(targetCalories),
		DietTags:      mealTags,
		Items:         planItems,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"meal_plan_id":   mealPlanID,
			"target_calories": targetCalories,
			"days":            planDays,
		},
	})
}

func calculateTargetCalories(user db.User, prefs db.UserPreferences, hasPrefs bool) int {
	if hasPrefs && prefs.CalorieTarget.Valid && prefs.CalorieTarget.Int32 > 0 {
		return int(prefs.CalorieTarget.Int32)
	}

	age := calculateAge(user.DateOfBirth)
	weight := user.WeightKg
	height := user.HeightCm

	genderConst := 5.0
	if strings.EqualFold(user.Gender, "female") {
		genderConst = -161.0
	}

	bmr := 10.0*weight + 6.25*height - 5.0*float64(age) + genderConst
	tdee := bmr * activityFactor(user.ActiveType)
	tdee += goalAdjustment(user.Goals)
	if tdee < 1200 {
		tdee = 1200
	}
	return int(math.Round(tdee))
}

func activityFactor(activeType db.ActiveType) float64 {
	switch activeType {
	case db.ActiveTypeVERYACTIVE:
		return 1.725
	case db.ActiveTypeMODERATELYACTIVE:
		return 1.55
	case db.ActiveTypeLIGHTLYACTIVE:
		return 1.375
	case db.ActiveTypeNOTVERYACTIVE:
		return 1.2
	default:
		return 1.2
	}
}

func goalAdjustment(goals []db.UserGoal) float64 {
	for _, goal := range goals {
		if goal == db.UserGoalWEIGHTLOSS {
			return -400
		}
	}
	for _, goal := range goals {
		if goal == db.UserGoalMUSCLEGAIN {
			return 300
		}
	}
	return 0
}

func mealRatios(includeSnack bool) map[db.MealTime]float64 {
	if includeSnack {
		return map[db.MealTime]float64{
			db.MealTimeBREAKFAST: 0.25,
			db.MealTimeLUNCH:     0.35,
			db.MealTimeDINNER:    0.30,
			db.MealTimeSNACK:     0.10,
		}
	}
	return map[db.MealTime]float64{
		db.MealTimeBREAKFAST: 0.30,
		db.MealTimeLUNCH:     0.40,
		db.MealTimeDINNER:    0.30,
	}
}

func calculateAge(dob time.Time) int {
	now := time.Now()
	years := now.Year() - dob.Year()
	if now.YearDay() < dob.YearDay() {
		years--
	}
	if years < 0 {
		return 0
	}
	return years
}

func parseIntDefault(raw string, fallback int) int {
	if raw == "" {
		return fallback
	}
	value := 0
	for _, ch := range raw {
		if ch < '0' || ch > '9' {
			return fallback
		}
		value = value*10 + int(ch-'0')
	}
	if value <= 0 {
		return fallback
	}
	return value
}

func pickFood(foods []db.Food, used map[int32]bool, avoid []string) (db.Food, bool) {
	for _, food := range foods {
		if used[food.ID] {
			continue
		}
		if matchesAvoid(food, avoid) {
			continue
		}
		return food, true
	}
	return db.Food{}, false
}

func matchesAvoid(food db.Food, avoid []string) bool {
	if len(avoid) == 0 {
		return false
	}
	name := strings.ToLower(food.Name)
	for _, term := range avoid {
		t := strings.ToLower(strings.TrimSpace(term))
		if t == "" {
			continue
		}
		if strings.Contains(name, t) {
			return true
		}
		for _, ing := range food.Ingredients {
			if strings.Contains(strings.ToLower(ing), t) {
				return true
			}
		}
	}
	return false
}

func toFoodSummary(food db.Food) foodSummary {
	return foodSummary{
		ID:       food.ID,
		Name:     food.Name,
		ImageUrl: nullString(food.ImageUrl),
		Category: nullFoodCategory(food.Category),
		Calories: nullFloat(food.Calories),
		ProteinG: nullFloat(food.ProteinG),
		CarbsG:   nullFloat(food.CarbsG),
		FatG:     nullFloat(food.FatG),
	}
}

func nullString(value sql.NullString) string {
	if value.Valid {
		return value.String
	}
	return ""
}

func nullFloat(value sql.NullFloat64) float64 {
	if value.Valid {
		return value.Float64
	}
	return 0
}

func nullFoodCategory(value db.NullFoodCategory) string {
	if value.Valid {
		return string(value.FoodCategory)
	}
	return ""
}
