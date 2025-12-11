package api

import (
	"database/sql"
	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"net/http"
	"strconv"
	"strings"
	"time"
)

func (server *Server) GetTDEE(ctx *gin.Context) {
	userPayload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(500, gin.H{"error": err.Error()})
		return
	}
	var user *token.UserPayload
	if userPayload != nil {
		user = &userPayload.User
	}
	if user == nil {
		ctx.JSON(401, gin.H{"error": "Unauthorized"})
		return
	}
	now := time.Now()
	age := now.Year() - user.DateOfBirth.Year()
	if now.YearDay() < user.DateOfBirth.YearDay() {
		age--
	}
	var bmr float64
	weightPart := 10.0 * user.WeightKg
	heightPart := 6.25 * user.HeightCm
	agePart := 5.0 * float64(age)
	if strings.ToLower(user.Gender) == "male" {
		bmr = weightPart + heightPart - agePart + 5
	} else {
		bmr = weightPart + heightPart - agePart - 161
	}
	var multiplier float64
	switch user.ActiveType {
	case db.ActiveTypeNOTVERYACTIVE:
		multiplier = 1.2
	case db.ActiveTypeLIGHTLYACTIVE:
		multiplier = 1.375
	case db.ActiveTypeMODERATELYACTIVE:
		multiplier = 1.55
	case db.ActiveTypeVERYACTIVE:
		multiplier = 1.725
	default:
		multiplier = 1.2
	}
	tdee := bmr * multiplier
	recommendedIntake := tdee
	goalAdjustment := 0.0
	for _, goal := range user.Goals {
		switch goal {
		case db.UserGoalWEIGHTLOSS:
			goalAdjustment = -300.0
		case db.UserGoalMUSCLEGAIN, db.UserGoalINCREASESTRENGTH:
			goalAdjustment = 300.0
		}
		if goal == db.UserGoalWEIGHTLOSS {
			break
		}
	}
	recommendedIntake += goalAdjustment
	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "TDEE and Goal Intake calculated",
		Data: map[string]interface{}{
			"stats": map[string]interface{}{
				"age":  age,
				"bmr":  bmr,
				"tdee": tdee,
			},
			"recommendation": map[string]interface{}{
				"daily_calorie_target": recommendedIntake,
				"adjustment":           goalAdjustment,
				"primary_goals":        user.Goals,
			},
		},
	})
}

type CreateMealPlanRequest struct {
	Title         string            `json:"title" binding:"required"`
	Description   string            `json:"description"`
	IsPublic      bool              `json:"is_public"`
	TotalCalories int32             `json:"total_calories"`
	DietTags      []db.DietType     `json:"diet_tags"`
	Items         []MealItemRequest `json:"items" binding:"required,min=1"`
}

type MealItemRequest struct {
	FoodID    int32       `json:"food_id" binding:"required"`
	DayNumber int32       `json:"day_number" binding:"required,min=1"`
	MealTime  db.MealTime `json:"meal_time" binding:"required"`
	Quantity  float64     `json:"quantity" binding:"required,gt=0"`
	OrderNo   int32       `json:"order_no"`
}

type FullMealPlanResponse struct {
	Plan db.MealPlan           `json:"plan_info"`
	Days map[int32]DaySchedule `json:"schedule"`
}

type DaySchedule map[string][]FlatFoodItem

type FlatFoodItem struct {
	FoodName string  `json:"food_name"`
	Calories float64 `json:"calories"`
	Quantity float64 `json:"quantity"`
}

var allowedDietTypes = map[string]bool{
	"VEGAN":       true,
	"VEGETARIAN":  true,
	"KETO":        true,
	"PALEO":       true,
	"GLUTEN_FREE": true,
	"DAIRY_FREE":  true,
	"NONE":        true,
}

func isValidDietType(d string) bool {
	return allowedDietTypes[d]
}
func (server *Server) CreateMealPlan(ctx *gin.Context) {
	var req CreateMealPlanRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	for _, item := range req.DietTags {
		if !isValidDietType(string(item)) {
			ctx.JSON(http.StatusBadRequest, gin.H{"error": "Invalid diet tag", "invalid_tag": item})
			return
		}
	}
	userPayload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}
	err = server.store.ExecTx(ctx, func(q *db.Queries) error {
		plan, err := q.CreateMealPlan(ctx, db.CreateMealPlanParams{
			Title:         req.Title,
			Description:   sql.NullString{String: req.Description, Valid: req.Description != ""},
			CreatorID:     userPayload.User.ID,
			IsPublic:      req.IsPublic,
			TotalCalories: req.TotalCalories,
			DietTags:      req.DietTags,
		})
		if err != nil {
			return err
		}

		for _, item := range req.Items {
			_, err := q.CreateMealPlanItem(ctx, db.CreateMealPlanItemParams{
				MealPlanID:         plan.ID,
				FoodID:             item.FoodID,
				DayNumber:          item.DayNumber,
				MealTime:           item.MealTime,
				QuantityMultiplier: item.Quantity,
				OrderNo:            item.OrderNo,
			})
			if err != nil {
				return err
			}
		}
		return nil
	})

	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to create meal plan", "details": err.Error()})
		return
	}

	ctx.JSON(http.StatusCreated, gin.H{"success": true, "message": "Meal Plan created successfully"})
}

func (server *Server) ListMealPlans(ctx *gin.Context) {
	userPayload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	type ListReq struct {
		PageID   int32 `form:"page_id" binding:"required,min=1"`
		PageSize int32 `form:"page_size" binding:"required,min=5,max=50"`
	}
	var req ListReq
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	plans, err := server.store.ListMealPlans(ctx, db.ListMealPlansParams{
		CreatorID: userPayload.User.ID,
		Limit:     int64(req.PageSize),
		Offset:    int64((req.PageID - 1) * req.PageSize),
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, gin.H{"plans": plans})
}

func (server *Server) GetMealPlan(ctx *gin.Context) {
	param := ctx.Param("id")
	if param == "" {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "id is required"})
		return
	}
	id, err := strconv.ParseInt(param, 10, 64)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "id is not a number"})
		return
	}

	plan, err := server.store.GetMealPlan(ctx, int32(id))
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "Meal Plan not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	items, err := server.store.GetMealPlanItems(ctx, int32(id))
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	schedule := make(map[int32]map[string][]interface{})

	for _, row := range items {
		day := row.DayNumber
		meal := string(row.MealTime)

		if _, ok := schedule[day]; !ok {
			schedule[day] = make(map[string][]interface{})
		}

		itemDetail := map[string]interface{}{
			"food_id":  row.FoodID,
			"name":     row.FoodName,
			"calories": row.Calories,
			"protein":  row.ProteinG,
			"carbs":    row.CarbsG,
			"fat":      row.FatG,
			"qty":      row.QuantityMultiplier,
			"image":    row.ImageUrl.String,
		}

		schedule[day][meal] = append(schedule[day][meal], itemDetail)
	}

	ctx.JSON(http.StatusOK, gin.H{
		"plan":     plan,
		"schedule": schedule,
	})
}

func (server *Server) ListDietTags(ctx *gin.Context) {
	tags, err := server.store.ListDietTags(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	ctx.JSON(http.StatusOK, tags)
}

type SearchByDietRequest struct {
	DietTag  string `form:"tag" binding:"required"`
	PageNum  int32  `form:"page_num" binding:"required,min=1"`
	PageSize int32  `form:"page_size" binding:"required,min=5,max=50"`
}

func (server *Server) SearchMealPlansByDiet(ctx *gin.Context) {
	var req SearchByDietRequest
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	userPayload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}
	if !isValidDietType(req.DietTag) {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "Invalid diet tag", "invalid_tag": req.DietTag})
		return
	}

	dietParam := db.DietType(req.DietTag)

	plans, err := server.store.GetMealPlansByDiet(ctx, db.GetMealPlansByDietParams{
		Column1:   dietParam,
		CreatorID: userPayload.User.ID,
		Limit:     int64(req.PageSize),
		Offset:    int64((req.PageNum - 1) * req.PageSize),
	})

	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, plans)
}
