package api

import (
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"github.com/gin-gonic/gin"
	"github.com/lib/pq"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"io"
	"log"
	"math"
	"net/http"
	"strings"
	"time"
)

type CreateMealPlanItemRequest struct {
	FoodID             int32       `json:"food_id" binding:"required,min=1"`
	DayNumber          int32       `json:"day_number" binding:"required,min=1"`
	MealTime           db.MealTime `json:"meal_time" binding:"required,oneof=BREAKFAST LUNCH DINNER SNACK PRE_WORKOUT POST_WORKOUT"`
	QuantityMultiplier float64     `json:"quantity_multiplier" binding:"required,gt=0"`
	OrderNo            int32       `json:"order_no" binding:"required,min=1"`
}

type CreateMealPlanRequest struct {
	Title                 string                      `json:"title" binding:"required"`
	Description           *string                     `json:"description"`
	IsPublic              bool                        `json:"is_public"`
	CreatedFor            *int32                      `json:"created_for"`
	DietTags              []db.DietType               `json:"diet_tags" binding:"required,dive,oneof=VEGAN VEGETARIAN KETO PALEO GLUTEN_FREE DAIRY_FREE NONE"`
	ImageURL              string                      `json:"image_url" binding:"omitempty,url,max=2048,min=10"`
	SourceAIPlanID        *int32                      `json:"source_ai_plan_id" binding:"omitempty,min=1"`
	SourceAIPlanDayNumber *int32                      `json:"source_ai_plan_day_number" binding:"omitempty,min=1,max=7"`
	Items                 []CreateMealPlanItemRequest `json:"items" binding:"required,dive"`
}

type MealPlanItemResponse struct {
	ID                 int32    `json:"id"`
	MealPlanID         int32    `json:"meal_plan_id"`
	FoodID             int32    `json:"food_id"`
	DayNumber          *int32   `json:"day_number"`
	MealTime           string   `json:"meal_time"`
	QuantityMultiplier *float64 `json:"quantity_multiplier"`
	OrderNo            int32    `json:"order_no"`
}

type MealPlanResponse struct {
	ID                    int32                  `json:"id"`
	Title                 string                 `json:"title"`
	Description           *string                `json:"description"`
	CreatorID             int32                  `json:"creator_id"`
	CreatedFor            *int32                 `json:"created_for"`
	IsPublic              *bool                  `json:"is_public"`
	Source                string                 `json:"source"`
	IsCurrent             bool                   `json:"is_current"`
	IsRecommended         bool                   `json:"is_recommended"`
	TotalCalories         *int32                 `json:"total_calories"`
	DietTags              []string               `json:"diet_tags"`
	CreatedAt             time.Time              `json:"created_at"`
	UpdatedAt             time.Time              `json:"updated_at"`
	ImageURL              *string                `json:"image_url"`
	SourceAIPlanID        *int32                 `json:"source_ai_plan_id,omitempty"`
	SourceAIPlanDayNumber *int32                 `json:"source_ai_plan_day_number,omitempty"`
	Items                 []MealPlanItemResponse `json:"items"`
}

func (server *Server) CreateMealPlan(ctx *gin.Context) {
	var req CreateMealPlanRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}
	if payload.User.Role != db.UserRoleNUTRITIONIST && req.IsPublic == true {
		ctx.JSON(http.StatusForbidden, gin.H{"error": "You are not authorized to create a public meal plan"})
		return
	}
	if req.SourceAIPlanID != nil {
		_, err := server.store.GetAIPlanByIDForUser(ctx, db.GetAIPlanByIDForUserParams{
			ID:     *req.SourceAIPlanID,
			UserID: payload.User.ID,
		})
		if err != nil {
			if errors.Is(err, sql.ErrNoRows) {
				ctx.JSON(http.StatusBadRequest, gin.H{"error": "AI plan link is invalid"})
				return
			}
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
	}
	var createdFor bool
	if req.CreatedFor != nil {
		if payload.User.Role != db.UserRoleNUTRITIONIST {
			ctx.JSON(http.StatusForbidden, gin.H{"error": "You are not authorized to create a meal plan for another user"})
			return
		}
		haveConnection, err := server.store.CheckActiveConnection(ctx, db.CheckActiveConnectionParams{
			User1:          payload.User.ID,
			User2:          *req.CreatedFor,
			ConnectionType: db.ConnectionTypeNUTRITIONISTCLIENT,
		})
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		if !haveConnection {
			ctx.JSON(http.StatusForbidden, gin.H{"error": "You cant create a meal plan for another user without a connection"})
			return
		}
		fmt.Println("Created for user:", *req.CreatedFor)
		createdFor = true

	}
	if req.ImageURL == "" {
		req.ImageURL = "https://cdn.apartmenttherapy.info/image/upload/f_auto,q_auto:eco,c_fit,w_730,h_488/k%2FPhoto%2FLarge%20Packages%2F2022-03-KESS-Tools%2Ffood-storage-glass-containers-horizontal"
	}

	arg := db.CreateMealPlanTxParams{
		Title:     req.Title,
		CreatorID: payload.User.ID,
		IsPublic:  sql.NullBool{Bool: req.IsPublic, Valid: true},
		DietTags:  req.DietTags,
		Items:     make([]db.CreateMealPlanItemParams, len(req.Items)),
		ImageURL:  sql.NullString{String: req.ImageURL, Valid: true},
		Source:    db.MealPlanSourceMANUAL,
	}
	if req.SourceAIPlanID != nil && req.SourceAIPlanDayNumber != nil {
		arg.Source = db.MealPlanSourceAIGENERATED
		arg.CreatedFor = sql.NullInt32{Int32: payload.User.ID, Valid: true}
	}
	if createdFor {
		arg.CreatedFor = sql.NullInt32{Int32: *req.CreatedFor, Valid: true}
	}
	if req.Description != nil {
		arg.Description = sql.NullString{String: *req.Description, Valid: true}
	}
	if req.SourceAIPlanID != nil {
		arg.SourceAiPlanID = sql.NullInt32{Int32: *req.SourceAIPlanID, Valid: true}
	}
	if req.SourceAIPlanDayNumber != nil {
		arg.SourceAiPlanDayNumber = sql.NullInt32{Int32: *req.SourceAIPlanDayNumber, Valid: true}
	}
	for i, itemReq := range req.Items {
		arg.Items[i] = db.CreateMealPlanItemParams{
			FoodID:             sql.NullInt32{Int32: itemReq.FoodID, Valid: true},
			DayNumber:          sql.NullInt32{Int32: itemReq.DayNumber, Valid: true},
			MealTime:           itemReq.MealTime,
			QuantityMultiplier: sql.NullFloat64{Float64: itemReq.QuantityMultiplier, Valid: true},
			OrderNo:            itemReq.OrderNo,
		}
	}
	txResult, err := server.store.CreateMealPlanTx(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	planResp := mealPlanResponseFromModel(txResult.MealPlan)

	var itemsResp []MealPlanItemResponse
	for _, item := range txResult.Items {
		iResp := MealPlanItemResponse{
			ID:         item.ID,
			MealPlanID: item.MealPlanID,
			MealTime:   string(item.MealTime),
			OrderNo:    item.OrderNo,
		}
		if item.FoodID.Valid {
			iResp.FoodID = item.FoodID.Int32
		}

		if item.DayNumber.Valid {
			iResp.DayNumber = &item.DayNumber.Int32
		}
		if item.QuantityMultiplier.Valid {
			iResp.QuantityMultiplier = &item.QuantityMultiplier.Float64
		}

		itemsResp = append(itemsResp, iResp)
	}

	if itemsResp == nil {
		itemsResp = []MealPlanItemResponse{}
	}

	planResp.Items = itemsResp

	ctx.JSON(http.StatusOK, planResp)
}

type ListMealPlansRequest struct {
	PageSize    int64  `form:"page_size" binding:"required,min=5,max=50"`
	PageNumber  int64  `form:"page_number" binding:"required,min=1"`
	IsPublic    *bool  `form:"is_public"`
	MinCalories *int32 `form:"min_calories"`
	MaxCalories *int32 `form:"max_calories"`
}

func (server *Server) ListMealPlans(ctx *gin.Context) {
	var req ListMealPlansRequest
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	isPublicQuery := req.IsPublic != nil && *req.IsPublic
	var mealPlansDB []db.MealPlan // Adjust to match whatever sqlc generates

	var minCal, maxCal sql.NullInt32
	if req.MinCalories != nil {
		minCal = sql.NullInt32{Int32: *req.MinCalories, Valid: true}
	}
	if req.MaxCalories != nil {
		maxCal = sql.NullInt32{Int32: *req.MaxCalories, Valid: true}
	}

	// ==========================================
	// ROUTE 1: PUBLIC EXPLORE FEED (Cached)
	// ==========================================
	if isPublicQuery {
		// Build strict cache key
		minC, maxC := 0, 0
		if req.MinCalories != nil {
			minC = int(*req.MinCalories)
		}
		if req.MaxCalories != nil {
			maxC = int(*req.MaxCalories)
		}

		cacheKey := fmt.Sprintf("mealplans:public:page:%d:size:%d:min:%d:max:%d",
			req.PageNumber, req.PageSize, minC, maxC)

		cachedData, err := server.Cloud.redis.Get(ctx, cacheKey).Result()
		if err == nil {
			var cachedPlans []MealPlanResponse
			if json.Unmarshal([]byte(cachedData), &cachedPlans) == nil {
				ctx.JSON(http.StatusOK, cachedPlans)
				return
			}
		}

		// Cache Miss: Query DB
		arg := db.ListPublicMealPlansParams{
			Limit:       req.PageSize,
			Offset:      (req.PageNumber - 1) * req.PageSize,
			MinCalories: minCal,
			MaxCalories: maxCal,
		}

		// Fetch from Public Query
		dbRes, err := server.store.ListPublicMealPlans(ctx, arg)
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		for _, p := range dbRes {
			mealPlansDB = append(mealPlansDB, db.MealPlan{
				ID: p.ID, Title: p.Title, Description: p.Description,
				CreatorID: p.CreatorID, CreatedFor: p.CreatedFor,
				IsPublic: p.IsPublic, TotalCalories: p.TotalCalories,
				DietTags: p.DietTags, CreatedAt: p.CreatedAt, UpdatedAt: p.UpdatedAt,
				ImageUrl: p.ImageUrl, SourceAiPlanID: p.SourceAiPlanID,
				SourceAiPlanDayNumber: p.SourceAiPlanDayNumber, Source: p.Source,
				IsCurrent: p.IsCurrent, IsRecommended: p.IsRecommended,
			})
		}

		// ==========================================
		// ROUTE 2: MY PRIVATE FEED (No Cache)
		// ==========================================
	} else {
		arg := db.ListMyMealPlansParams{
			UserID:      sql.NullInt32{Int32: payload.User.ID, Valid: true},
			Limit:       req.PageSize,
			Offset:      (req.PageNumber - 1) * req.PageSize,
			MinCalories: minCal,
			MaxCalories: maxCal,
		}

		dbRes, err := server.store.ListMyMealPlans(ctx, arg)
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}

		for _, p := range dbRes {
			mealPlansDB = append(mealPlansDB, db.MealPlan{
				ID: p.ID, Title: p.Title, Description: p.Description,
				CreatorID: p.CreatorID, CreatedFor: p.CreatedFor,
				IsPublic: p.IsPublic, TotalCalories: p.TotalCalories,
				DietTags: p.DietTags, CreatedAt: p.CreatedAt, UpdatedAt: p.UpdatedAt,
				ImageUrl: p.ImageUrl, SourceAiPlanID: p.SourceAiPlanID,
				SourceAiPlanDayNumber: p.SourceAiPlanDayNumber, Source: p.Source,
				IsCurrent: p.IsCurrent, IsRecommended: p.IsRecommended,
			})
		}
	}
	var resp []MealPlanResponse
	for _, plan := range mealPlansDB {
		resp = append(resp, mealPlanResponseFromModel(plan))
	}

	if resp == nil {
		resp = []MealPlanResponse{}
	}

	// Save to Redis ONLY if it was a public query
	if isPublicQuery {
		minC, maxC := 0, 0
		if req.MinCalories != nil {
			minC = int(*req.MinCalories)
		}
		if req.MaxCalories != nil {
			maxC = int(*req.MaxCalories)
		}

		cacheKey := fmt.Sprintf("mealplans:public:page:%d:size:%d:min:%d:max:%d",
			req.PageNumber, req.PageSize, minC, maxC)

		jsonBytes, _ := json.Marshal(resp)
		server.Cloud.redis.Set(ctx, cacheKey, jsonBytes, 10*time.Minute)
	}

	ctx.JSON(http.StatusOK, resp)
}

type MealPlanItemDetailResponse struct {
	ID                 int32    `json:"id"`
	MealPlanID         int32    `json:"meal_plan_id"`
	FoodID             *int32   `json:"food_id,omitempty"`
	DayNumber          *int32   `json:"day_number"`
	MealTime           string   `json:"meal_time"`
	QuantityMultiplier *float64 `json:"quantity_multiplier"`
	OrderNo            int32    `json:"order_no"`
	FoodName           string   `json:"food_name"`
	FoodCategory       *string  `json:"food_category,omitempty"`
	FoodCalories       float64  `json:"food_calories"`
	FoodProtein        float64  `json:"food_protein"`
	FoodCarbs          float64  `json:"food_carbs"`
	FoodFat            float64  `json:"food_fat"`
	FoodImageUrl       *string  `json:"food_image_url"`
	CookingMethod      *string  `json:"cooking_method"`
	Ingredients        []string `json:"ingredients"`
	PortionDescription []string `json:"portion_description"`
	IsSourceMissing    bool     `json:"is_source_missing"`
}

type MealPlanDetailResponse struct {
	ID                    int32                        `json:"id"`
	Title                 string                       `json:"title"`
	Description           *string                      `json:"description"`
	CreatorID             int32                        `json:"creator_id"`
	CreatedFor            *int32                       `json:"created_for"`
	IsPublic              *bool                        `json:"is_public"`
	Source                string                       `json:"source"`
	IsCurrent             bool                         `json:"is_current"`
	IsRecommended         bool                         `json:"is_recommended"`
	TotalCalories         *int32                       `json:"total_calories"`
	DietTags              []string                     `json:"diet_tags"`
	CreatedAt             time.Time                    `json:"created_at"`
	UpdatedAt             time.Time                    `json:"updated_at"`
	SourceAIPlanID        *int32                       `json:"source_ai_plan_id,omitempty"`
	SourceAIPlanDayNumber *int32                       `json:"source_ai_plan_day_number,omitempty"`
	Items                 []MealPlanItemDetailResponse `json:"items"`
}

func mealPlanResponseFromModel(plan db.MealPlan) MealPlanResponse {
	resp := MealPlanResponse{
		ID:            plan.ID,
		Title:         plan.Title,
		CreatorID:     plan.CreatorID,
		Source:        string(plan.Source),
		IsCurrent:     plan.IsCurrent,
		IsRecommended: plan.IsRecommended,
		CreatedAt:     plan.CreatedAt.Time,
		UpdatedAt:     plan.UpdatedAt.Time,
		Items:         []MealPlanItemResponse{},
	}

	if plan.Description.Valid {
		resp.Description = &plan.Description.String
	}
	if plan.CreatedFor.Valid {
		resp.CreatedFor = &plan.CreatedFor.Int32
	}
	if plan.IsPublic.Valid {
		resp.IsPublic = &plan.IsPublic.Bool
	}
	if plan.TotalCalories.Valid {
		resp.TotalCalories = &plan.TotalCalories.Int32
	}
	if plan.ImageUrl.Valid {
		resp.ImageURL = &plan.ImageUrl.String
	}
	if plan.SourceAiPlanID.Valid {
		resp.SourceAIPlanID = &plan.SourceAiPlanID.Int32
	}
	if plan.SourceAiPlanDayNumber.Valid {
		resp.SourceAIPlanDayNumber = &plan.SourceAiPlanDayNumber.Int32
	}

	for _, tag := range plan.DietTags {
		resp.DietTags = append(resp.DietTags, string(tag))
	}
	if resp.DietTags == nil {
		resp.DietTags = []string{}
	}

	return resp
}

func mealPlanDetailResponseFromModel(plan db.MealPlan) MealPlanDetailResponse {
	resp := MealPlanDetailResponse{
		ID:            plan.ID,
		Title:         plan.Title,
		CreatorID:     plan.CreatorID,
		Source:        string(plan.Source),
		IsCurrent:     plan.IsCurrent,
		IsRecommended: plan.IsRecommended,
		CreatedAt:     plan.CreatedAt.Time,
		UpdatedAt:     plan.UpdatedAt.Time,
		Items:         []MealPlanItemDetailResponse{},
	}

	if plan.Description.Valid {
		resp.Description = &plan.Description.String
	}
	if plan.CreatedFor.Valid {
		resp.CreatedFor = &plan.CreatedFor.Int32
	}
	if plan.IsPublic.Valid {
		resp.IsPublic = &plan.IsPublic.Bool
	}
	if plan.TotalCalories.Valid {
		resp.TotalCalories = &plan.TotalCalories.Int32
	}
	if plan.SourceAiPlanID.Valid {
		resp.SourceAIPlanID = &plan.SourceAiPlanID.Int32
	}
	if plan.SourceAiPlanDayNumber.Valid {
		resp.SourceAIPlanDayNumber = &plan.SourceAiPlanDayNumber.Int32
	}

	for _, tag := range plan.DietTags {
		resp.DietTags = append(resp.DietTags, string(tag))
	}
	if resp.DietTags == nil {
		resp.DietTags = []string{}
	}

	return resp
}

type getMealPlanRequest struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

func (server *Server) DeleteMealPlan(ctx *gin.Context) {
	var req getMealPlanRequest
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	mealPlan, err := server.store.GetMealPlan(ctx, req.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "Meal plan not found or you do not have permission to delete it"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	if mealPlan.CreatorID != payload.User.ID {
		ctx.JSON(http.StatusNotFound, gin.H{"error": "Meal plan not found or you do not have permission to delete it"})
		return
	}

	linkedCurrentPlanID := int32(0)
	if mealPlan.SourceAiPlanID.Valid && mealPlan.CreatedFor.Valid {
		currentPlan, err := server.store.GetCurrentAIPlan(ctx, mealPlan.CreatedFor.Int32)
		if err != nil && !errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		if err == nil && currentPlan.ID == mealPlan.SourceAiPlanID.Int32 {
			linkedCurrentPlanID = currentPlan.ID
		}
	}

	deleted, err := server.store.DeleteMealPlan(ctx, db.DeleteMealPlanParams{
		ID:        req.ID,
		CreatorID: payload.User.ID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "Meal plan not found or you do not have permission to delete it"})
			return
		}
		var pgErr *pq.Error
		if errors.As(err, &pgErr) && string(pgErr.Code) == "23503" {
			ctx.JSON(http.StatusConflict, gin.H{
				"error": "This meal plan is still referenced elsewhere and cannot be deleted until those links are removed.",
			})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if linkedCurrentPlanID != 0 && mealPlan.CreatedFor.Valid {
		actor := payload.User.ToDBUser()
		server.notifyAIPlanMealPlanRemoved(ctx, mealPlan.CreatedFor.Int32, linkedCurrentPlanID, mealPlan.Title, &actor)
	}

	ctx.JSON(http.StatusOK, gin.H{
		"success":      true,
		"message":      "Meal plan deleted successfully.",
		"meal_plan_id": deleted.ID,
	})
}

func (server *Server) GetMealPlanDetail(ctx *gin.Context) {
	var req getMealPlanRequest
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	plan, err := server.store.GetMealPlan(ctx, req.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "Meal plan not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	isAuthorized := false

	if plan.IsPublic.Valid && plan.IsPublic.Bool {
		isAuthorized = true // It is published
	} else if plan.CreatorID == payload.User.ID {
		isAuthorized = true // I am the creator
	} else if plan.CreatedFor.Valid && plan.CreatedFor.Int32 == payload.User.ID {
		isAuthorized = true // It was assigned to me
	} else if payload.User.Role == db.UserRoleNUTRITIONIST {
		var clientID int32
		if plan.CreatedFor.Valid {
			clientID = plan.CreatedFor.Int32
			_, err := server.store.CheckActiveConnection(ctx, db.CheckActiveConnectionParams{
				User1:          payload.User.ID,
				User2:          clientID,
				ConnectionType: db.ConnectionTypeNUTRITIONISTCLIENT,
			})
			if err == nil {
				isAuthorized = true
			}
		}
	}

	if !isAuthorized {
		ctx.JSON(http.StatusForbidden, gin.H{"error": "You do not have permission to view this private meal plan"})
		return
	}

	items, err := server.store.ListMealPlanItemsWithFood(ctx, plan.ID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	resp := mealPlanDetailResponseFromModel(plan)

	for _, item := range items {
		iResp := MealPlanItemDetailResponse{
			ID:              item.ID,
			MealPlanID:      item.MealPlanID,
			MealTime:        string(item.MealTime),
			OrderNo:         item.OrderNo,
			FoodName:        item.FoodName,
			IsSourceMissing: !item.FoodID.Valid,
		}

		if item.FoodID.Valid {
			iResp.FoodID = &item.FoodID.Int32
		}
		if item.Category.Valid {
			category := string(item.Category.FoodCategory)
			iResp.FoodCategory = &category
		}

		if item.DayNumber.Valid {
			iResp.DayNumber = &item.DayNumber.Int32
		}
		if item.QuantityMultiplier.Valid {
			iResp.QuantityMultiplier = &item.QuantityMultiplier.Float64
		}
		if item.FoodImageUrl.Valid {
			iResp.FoodImageUrl = &item.FoodImageUrl.String
		}
		if item.CookingMethod.Valid {
			iResp.CookingMethod = &item.CookingMethod.String
		}

		iResp.FoodCalories = item.FoodCalories
		iResp.FoodProtein = item.FoodProtein
		iResp.FoodCarbs = item.FoodCarbs
		iResp.FoodFat = item.FoodFat
		iResp.PortionDescription = item.PortionDescription
		if iResp.PortionDescription == nil {
			iResp.PortionDescription = []string{} // Prevent null in JSON
		}

		resp.Items = append(resp.Items, iResp)
	}
	ctx.JSON(http.StatusOK, resp)
}

func (server *Server) SetCurrentMealPlan(ctx *gin.Context) {
	var req getMealPlanRequest
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	var selected db.MealPlan
	err = server.store.ExecTx(ctx, func(q db.Querier) error {
		plan, err := q.GetMealPlan(ctx, req.ID)
		if err != nil {
			return err
		}
		if plan.Source != db.MealPlanSourceAIGENERATED || !plan.CreatedFor.Valid || plan.CreatedFor.Int32 != payload.User.ID {
			return sql.ErrNoRows
		}

		currentUser := sql.NullInt32{Int32: payload.User.ID, Valid: true}
		if err := q.ClearCurrentAIMealPlans(ctx, currentUser); err != nil {
			return err
		}

		selected, err = q.MarkAIMealPlanCurrent(ctx, db.MarkAIMealPlanCurrentParams{
			ID:     req.ID,
			UserID: currentUser,
		})
		return err
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "AI meal plan not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, mealPlanResponseFromModel(selected))
}

type applyMealPlanRequest struct {
	StartDate string `json:"start_date" binding:"required,datetime=2006-01-02"`
}

type applyMealPlanUri struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

func (server *Server) ApplyMealPlan(ctx *gin.Context) {
	var uri applyMealPlanUri
	if err := ctx.ShouldBindUri(&uri); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	var req applyMealPlanRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	// Parse the strict date format from the frontend
	startDate, err := time.Parse("2006-01-02", req.StartDate)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "Invalid date format. Please use YYYY-MM-DD"})
		return
	}

	err = server.store.ApplyMealPlanTx(ctx, db.ApplyMealPlanTxParams{
		UserID:     payload.User.ID,
		MealPlanID: uri.ID,
		StartDate:  startDate,
	})

	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, gin.H{
		"message": "Meal plan successfully scheduled. Your daily diary has been updated.",
	})
}

type NutritionLogResponse struct {
	ID              int32   `json:"id"`
	FoodID          *int32  `json:"food_id"`
	MealPlanID      *int32  `json:"meal_plan_id"`
	MealTime        string  `json:"meal_time"`
	Name            string  `json:"name"`
	Calories        float64 `json:"calories"`
	Protein         float64 `json:"protein"`
	Carbs           float64 `json:"carbs"`
	Fat             float64 `json:"fat"`
	PortionConsumed float64 `json:"portion_consumed"`
	ImageUrl        *string `json:"image_url"`
	Status          string  `json:"status"`
}

type DailyDiarySummary struct {
	CaloriesConsumed  float64 `json:"calories_consumed"`
	ProteinConsumed   float64 `json:"protein_consumed"`
	CarbsConsumed     float64 `json:"carbs_consumed"`
	FatConsumed       float64 `json:"fat_consumed"`
	CaloriesPlanned   float64 `json:"calories_planned"`
	ProteinPlanned    float64 `json:"protein_planned"`
	CarbsPlanned      float64 `json:"carbs_planned"`
	FatPlanned        float64 `json:"fat_planned"`
	CaloriesBurned    float64 `json:"calories_burned"`
	NetCalories       float64 `json:"net_calories"`
	CaloriesRemaining float64 `json:"calories_remaining"`
}
type MealGroup struct {
	MealTime string                 `json:"meal_time"`
	Items    []NutritionLogResponse `json:"items"`
}

type DailyDiaryResponse struct {
	Date    string            `json:"date"`
	Summary DailyDiarySummary `json:"summary"`
	Meals   []MealGroup       `json:"meals"`
}

type getDailyDiaryRequest struct {
	Date string `form:"date" binding:"required,datetime=2006-01-02"`
}

func (server *Server) GetDailyDiary(ctx *gin.Context) {
	var req getDailyDiaryRequest

	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	targetDate, err := time.Parse("2006-01-02", req.Date)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "Invalid date format"})
		return
	}

	logs, err := server.store.GetDailyNutritionDiary(ctx, db.GetDailyNutritionDiaryParams{
		UserID:  payload.User.ID,
		LogDate: targetDate,
	})

	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	resp := DailyDiaryResponse{
		Date:    req.Date,
		Summary: DailyDiarySummary{},
		Meals:   []MealGroup{},
	}
	var currentGroup *MealGroup
	for _, log := range logs {
		item := NutritionLogResponse{
			ID:              log.ID,
			MealTime:        string(log.MealTime),
			Name:            log.NameSnapshot,
			Calories:        log.CaloriesLogged,
			PortionConsumed: 1.0, // Default value
			Status:          string(log.Status),
		}

		if log.FoodID.Valid {
			item.FoodID = &log.FoodID.Int32
		}
		if log.MealPlanID.Valid {
			item.MealPlanID = &log.MealPlanID.Int32
		}
		if log.ImageUrl.Valid {
			item.ImageUrl = &log.ImageUrl.String
		}
		if log.PortionConsumed.Valid {
			item.PortionConsumed = log.PortionConsumed.Float64
		}
		if log.ProteinLogged.Valid {
			item.Protein = log.ProteinLogged.Float64
		}
		if log.CarbsLogged.Valid {
			item.Carbs = log.CarbsLogged.Float64
		}
		if log.FatLogged.Valid {
			item.Fat = log.FatLogged.Float64
		}
		mealTimeStr := string(log.MealTime)

		if currentGroup == nil || currentGroup.MealTime != mealTimeStr {
			resp.Meals = append(resp.Meals, MealGroup{
				MealTime: mealTimeStr,
				Items:    []NutritionLogResponse{},
			})
			// Point tracker to the newly created group at the end of the slice
			currentGroup = &resp.Meals[len(resp.Meals)-1]
		}
		currentGroup.Items = append(currentGroup.Items, item)

		// Calculate the Summary Math
		if item.Status == string(db.LogStatusLOGGED) {
			resp.Summary.CaloriesConsumed += item.Calories
			resp.Summary.ProteinConsumed += item.Protein
			resp.Summary.CarbsConsumed += item.Carbs
			resp.Summary.FatConsumed += item.Fat
		} else if item.Status == string(db.LogStatusPLANNED) {
			resp.Summary.CaloriesPlanned += item.Calories
			resp.Summary.ProteinPlanned += item.Protein
			resp.Summary.CarbsPlanned += item.Carbs
			resp.Summary.FatPlanned += item.Fat
		}
	}

	dayEnd := targetDate.AddDate(0, 0, 1)
	caloriesBurned, err := server.store.GetDailyWorkoutCaloriesBurned(ctx, db.GetDailyWorkoutCaloriesBurnedParams{
		UserID:    payload.User.ID,
		StartTime: sql.NullTime{Time: targetDate, Valid: true},
		EndTime:   sql.NullTime{Time: dayEnd, Valid: true},
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	resp.Summary.CaloriesBurned = caloriesBurned
	resp.Summary.NetCalories = resp.Summary.CaloriesConsumed - caloriesBurned
	if resp.Summary.CaloriesPlanned > 0 {
		resp.Summary.CaloriesRemaining = resp.Summary.CaloriesPlanned - resp.Summary.NetCalories
	}

	ctx.JSON(http.StatusOK, resp)
}

type consumeLogUri struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

func (server *Server) ConsumePlannedLog(ctx *gin.Context) {
	var uri consumeLogUri
	if err := ctx.ShouldBindUri(&uri); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	log, err := server.store.ConsumePlannedLog(ctx, db.ConsumePlannedLogParams{
		ID:     uri.ID,
		UserID: payload.User.ID,
	})

	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{
				"error": "Planned food not found, does not belong to you, or is already logged.",
			})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, log)
}

type logFoodRequest struct {
	FoodID          int32   `json:"food_id" binding:"required,min=1"`
	LogDate         string  `json:"log_date" binding:"required,datetime=2006-01-02"`
	MealTime        string  `json:"meal_time" binding:"required,oneof=BREAKFAST LUNCH DINNER SNACK PRE_WORKOUT POST_WORKOUT"`
	PortionConsumed float64 `json:"portion_consumed" binding:"required,gt=0"`
}

type AnalyzePhotoAIResponse struct {
	RequestID    string                `json:"request_id"`
	ModelVersion string                `json:"model_version"`
	LatencyMs    int                   `json:"latency_ms"`
	DishName     *string               `json:"dish_name"`
	CaloriesKcal *float64              `json:"calories_kcal"`
	Predictions  []InferencePrediction `json:"predictions"`
}

type AnalyzePhotoFoodCandidateResponse struct {
	FoodID                     int32    `json:"food_id"`
	Name                       string   `json:"name"`
	ImageURL                   *string  `json:"image_url"`
	Category                   *string  `json:"category"`
	CookingMethod              *string  `json:"cooking_method"`
	Ingredients                []string `json:"ingredients"`
	PortionDescription         []string `json:"portion_description"`
	Calories                   *float64 `json:"calories"`
	ProteinG                   *float64 `json:"protein_g"`
	CarbsG                     *float64 `json:"carbs_g"`
	FatG                       *float64 `json:"fat_g"`
	MatchedLabel               string   `json:"matched_label"`
	MatchType                  string   `json:"match_type"`
	RankScore                  float64  `json:"rank_score"`
	AIScore                    *float64 `json:"ai_score"`
	SuggestedPortionMultiplier float64  `json:"suggested_portion_multiplier"`
	SuggestedLoggedCalories    *float64 `json:"suggested_logged_calories"`
	PortionReason              string   `json:"portion_reason"`
}

type AnalyzePhotoResponse struct {
	Analysis       AnalyzePhotoAIResponse              `json:"analysis"`
	FoodCandidates []AnalyzePhotoFoodCandidateResponse `json:"food_candidates"`
}

func (server *Server) AnalyzeNutritionPhoto(ctx *gin.Context) {
	if server.inference == nil {
		ctx.JSON(http.StatusServiceUnavailable, gin.H{"error": "inference service is not configured"})
		return
	}
	if server.foodLookup == nil {
		ctx.JSON(http.StatusServiceUnavailable, gin.H{"error": "food lookup service is not configured"})
		return
	}
	if _, err := server.GetPayload(ctx); err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	fileHeader, err := ctx.FormFile("file")
	if err != nil {
		if errors.Is(err, http.ErrMissingFile) {
			ctx.JSON(http.StatusBadRequest, gin.H{"error": "file is required"})
			return
		}
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "invalid multipart form"})
		return
	}

	file, err := fileHeader.Open()
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to read uploaded file"})
		return
	}
	defer file.Close()

	data, err := io.ReadAll(file)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to read uploaded file"})
		return
	}
	if len(data) == 0 {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "uploaded file is empty"})
		return
	}

	contentType := strings.TrimSpace(fileHeader.Header.Get("Content-Type"))
	if contentType == "" || contentType == "application/octet-stream" {
		contentType = http.DetectContentType(data)
	}

	analysis, err := server.inference.Predict(ctx, fileHeader.Filename, contentType, data)
	if err != nil {
		log.Printf("AnalyzeNutritionPhoto inference error: filename=%q content_type=%q err=%v", fileHeader.Filename, contentType, err)
		server.handleAnalyzePhotoInferenceError(ctx, err)
		return
	}

	labels, scoreByLabel := collectAnalyzePhotoLabels(analysis)
	log.Printf("AnalyzeNutritionPhoto inference success: request_id=%q dish_name=%v labels=%v", analysis.RequestID, analysis.DishName, labels)
	lookupResults, err := server.foodLookup.LookupFoods(ctx, labels, 5)
	if err != nil {
		log.Printf("AnalyzeNutritionPhoto food lookup error: request_id=%q labels=%v err=%v", analysis.RequestID, labels, err)
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to lookup food candidates"})
		return
	}
	log.Printf("AnalyzeNutritionPhoto food lookup success: request_id=%q candidates=%d", analysis.RequestID, len(lookupResults))

	resp := AnalyzePhotoResponse{
		Analysis: AnalyzePhotoAIResponse{
			RequestID:    analysis.RequestID,
			ModelVersion: analysis.ModelVersion,
			LatencyMs:    analysis.LatencyMs,
			DishName:     analysis.DishName,
			CaloriesKcal: analysis.CaloriesKcal,
			Predictions:  analysis.Predictions,
		},
		FoodCandidates: make([]AnalyzePhotoFoodCandidateResponse, 0, len(lookupResults)),
	}
	if resp.Analysis.Predictions == nil {
		resp.Analysis.Predictions = []InferencePrediction{}
	}

	for _, candidate := range lookupResults {
		item := AnalyzePhotoFoodCandidateResponse{
			FoodID:             candidate.Food.ID,
			Name:               candidate.Food.Name,
			Ingredients:        candidate.Food.Ingredients,
			PortionDescription: candidate.Food.PortionDescription,
			MatchedLabel:       candidate.MatchedLabel,
			MatchType:          candidate.MatchType,
			RankScore:          candidate.RankScore,
		}
		if item.Ingredients == nil {
			item.Ingredients = []string{}
		}
		if item.PortionDescription == nil {
			item.PortionDescription = []string{}
		}
		if candidate.Food.ImageUrl.Valid {
			item.ImageURL = &candidate.Food.ImageUrl.String
		}
		if candidate.Food.Category.Valid {
			category := string(candidate.Food.Category.FoodCategory)
			item.Category = &category
		}
		if candidate.Food.CookingMethod.Valid {
			item.CookingMethod = &candidate.Food.CookingMethod.String
		}
		if candidate.Food.Calories.Valid {
			item.Calories = &candidate.Food.Calories.Float64
		}
		if candidate.Food.ProteinG.Valid {
			item.ProteinG = &candidate.Food.ProteinG.Float64
		}
		if candidate.Food.CarbsG.Valid {
			item.CarbsG = &candidate.Food.CarbsG.Float64
		}
		if candidate.Food.FatG.Valid {
			item.FatG = &candidate.Food.FatG.Float64
		}
		if score, ok := scoreByLabel[strings.ToLower(strings.TrimSpace(candidate.MatchedLabel))]; ok {
			item.AIScore = &score
		}
		item.SuggestedPortionMultiplier, item.SuggestedLoggedCalories, item.PortionReason = buildSuggestedPortion(analysis.CaloriesKcal, candidate.Food)
		resp.FoodCandidates = append(resp.FoodCandidates, item)
	}

	ctx.JSON(http.StatusOK, resp)
}

func (server *Server) handleAnalyzePhotoInferenceError(ctx *gin.Context, err error) {
	var inferenceErr *InferenceClientError
	if errors.As(err, &inferenceErr) {
		status := http.StatusBadGateway
		switch inferenceErr.StatusCode {
		case http.StatusBadRequest, http.StatusUnsupportedMediaType, http.StatusRequestEntityTooLarge:
			status = inferenceErr.StatusCode
		}
		ctx.JSON(status, gin.H{"error": inferenceErr.Message()})
		return
	}
	ctx.JSON(http.StatusBadGateway, gin.H{"error": "failed to analyze photo"})
}

func collectAnalyzePhotoLabels(analysis InferencePredictResponse) ([]string, map[string]float64) {
	labels := make([]string, 0, len(analysis.Predictions)+1)
	scoreByLabel := make(map[string]float64, len(analysis.Predictions))
	seen := make(map[string]struct{}, len(analysis.Predictions)+1)

	addLabel := func(label string, score *float64) {
		trimmed := strings.TrimSpace(label)
		if trimmed == "" {
			return
		}
		key := strings.ToLower(trimmed)
		if score != nil {
			if existing, ok := scoreByLabel[key]; !ok || *score > existing {
				scoreByLabel[key] = *score
			}
		}
		if _, exists := seen[key]; exists {
			return
		}
		seen[key] = struct{}{}
		labels = append(labels, trimmed)
	}

	if analysis.DishName != nil {
		addLabel(*analysis.DishName, nil)
	}
	for _, prediction := range analysis.Predictions {
		score := prediction.Score
		addLabel(prediction.Label, &score)
	}

	if labels == nil {
		labels = []string{}
	}
	return labels, scoreByLabel
}

func buildSuggestedPortion(aiCalories *float64, food db.Food) (float64, *float64, string) {
	const (
		defaultMultiplier = 1.0
		minMultiplier     = 0.25
		maxMultiplier     = 4.0
	)

	if aiCalories != nil && food.Calories.Valid && food.Calories.Float64 > 0 {
		multiplier := roundToQuarter(*aiCalories / food.Calories.Float64)
		if multiplier < minMultiplier {
			multiplier = minMultiplier
		}
		if multiplier > maxMultiplier {
			multiplier = maxMultiplier
		}
		loggedCalories := food.Calories.Float64 * multiplier
		return multiplier, &loggedCalories, "ai_calories_ratio"
	}

	if food.Calories.Valid {
		loggedCalories := food.Calories.Float64 * defaultMultiplier
		return defaultMultiplier, &loggedCalories, "default_1x"
	}

	return defaultMultiplier, nil, "default_1x"
}

func roundToQuarter(value float64) float64 {
	if value <= 0 {
		return 0
	}
	return math.Round(value*4) / 4
}

func (server *Server) CreateManualNutritionLog(ctx *gin.Context) {
	var req logFoodRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	logDate, err := time.Parse("2006-01-02", req.LogDate)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "Invalid date format. Please use YYYY-MM-DD"})
		return
	}

	log, err := server.store.CreateManualNutritionLog(ctx, db.CreateManualNutritionLogParams{
		UserID:          payload.User.ID,
		LogDate:         logDate,
		MealTime:        db.MealTime(req.MealTime),
		PortionConsumed: sql.NullFloat64{Float64: req.PortionConsumed, Valid: true},
		FoodID:          req.FoodID,
	})

	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "Food item not found in the database"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, log)
}

func (server *Server) GenerateMealPlan(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	goal := db.UserGoalHEALTHMANAGEMENT
	if len(payload.User.Goals) > 0 {
		goal = payload.User.Goals[0]
	}
	targets := CalculateNutritionTargets(db.User{
		Gender:      payload.User.Gender,
		DateOfBirth: payload.User.DateOfBirth,
		HeightCm:    payload.User.HeightCm,
		WeightKg:    payload.User.WeightKg,
		ActiveType:  payload.User.ActiveType,
	}, goal)
	targetCals := float64(targets.Calories)

	randomFoods, err := server.store.GetRandomFoods(ctx, 32)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	highProteinFoods, err := server.store.GetRandomHighProteinFoods(ctx, 32)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if len(randomFoods) == 0 || len(highProteinFoods) == 0 {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Not enough food in database. Ensure the seed data is present."})
		return
	}

	var items []db.CreateMealPlanItemParams

	for day := 1; day <= 7; day++ {
		bfFood := randomFoods[(day*2-2)%len(randomFoods)]
		snFood := randomFoods[(day*2-1)%len(randomFoods)]

		luFood := highProteinFoods[(day*2-2)%len(highProteinFoods)]
		dnFood := highProteinFoods[(day*2-1)%len(highProteinFoods)]

		if len(randomFoods) >= 14 {
			bfFood = randomFoods[(day*2-2)%len(randomFoods)]
			snFood = randomFoods[(day*2-1)%len(randomFoods)]
		}
		if len(highProteinFoods) >= 14 {
			luFood = highProteinFoods[(day*2-2)%len(highProteinFoods)]
			dnFood = highProteinFoods[(day*2-1)%len(highProteinFoods)]
		}

		if len(randomFoods) >= 28 {
			bfFood = randomFoods[(day*4-4)%len(randomFoods)]
			snFood = randomFoods[(day*4-2)%len(randomFoods)]
		}
		if len(highProteinFoods) >= 28 {
			luFood = highProteinFoods[(day*4-4)%len(highProteinFoods)]
			dnFood = highProteinFoods[(day*4-2)%len(highProteinFoods)]
		}

		// Scaling: Breakfast 25%, Snack 15%, Lunch 30%, Dinner 30%
		bfTarget := targetCals * 0.25
		snTarget := targetCals * 0.15
		luTarget := targetCals * 0.30
		dnTarget := targetCals * 0.30

		bfMult := 1.0
		if bfFood.Calories.Valid && bfFood.Calories.Float64 > 0 {
			bfMult = bfTarget / bfFood.Calories.Float64
		}
		snMult := 1.0
		if snFood.Calories.Valid && snFood.Calories.Float64 > 0 {
			snMult = snTarget / snFood.Calories.Float64
		}
		luMult := 1.0
		if luFood.Calories.Valid && luFood.Calories.Float64 > 0 {
			luMult = luTarget / luFood.Calories.Float64
		}
		dnMult := 1.0
		if dnFood.Calories.Valid && dnFood.Calories.Float64 > 0 {
			dnMult = dnTarget / dnFood.Calories.Float64
		}

		items = append(items, db.CreateMealPlanItemParams{
			FoodID:             sql.NullInt32{Int32: bfFood.ID, Valid: true},
			DayNumber:          sql.NullInt32{Int32: int32(day), Valid: true},
			MealTime:           db.MealTimeBREAKFAST,
			QuantityMultiplier: sql.NullFloat64{Float64: bfMult, Valid: true},
			OrderNo:            1,
		})
		items = append(items, db.CreateMealPlanItemParams{
			FoodID:             sql.NullInt32{Int32: luFood.ID, Valid: true},
			DayNumber:          sql.NullInt32{Int32: int32(day), Valid: true},
			MealTime:           db.MealTimeLUNCH,
			QuantityMultiplier: sql.NullFloat64{Float64: luMult, Valid: true},
			OrderNo:            2,
		})
		items = append(items, db.CreateMealPlanItemParams{
			FoodID:             sql.NullInt32{Int32: snFood.ID, Valid: true},
			DayNumber:          sql.NullInt32{Int32: int32(day), Valid: true},
			MealTime:           db.MealTimeSNACK,
			QuantityMultiplier: sql.NullFloat64{Float64: snMult, Valid: true},
			OrderNo:            3,
		})
		items = append(items, db.CreateMealPlanItemParams{
			FoodID:             sql.NullInt32{Int32: dnFood.ID, Valid: true},
			DayNumber:          sql.NullInt32{Int32: int32(day), Valid: true},
			MealTime:           db.MealTimeDINNER,
			QuantityMultiplier: sql.NullFloat64{Float64: dnMult, Valid: true},
			OrderNo:            4,
		})
	}

	arg := db.CreateMealPlanTxParams{
		Title:         "7-Day Personalized Template",
		Description:   sql.NullString{String: "Auto-generated based on your current goal and metrics.", Valid: true},
		CreatorID:     payload.User.ID,
		CreatedFor:    sql.NullInt32{Int32: payload.User.ID, Valid: true},
		IsPublic:      sql.NullBool{Bool: false, Valid: true},
		DietTags:      []db.DietType{},
		ImageURL:      sql.NullString{String: "https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcQbNBAQT9G2Q_fGwc-YkuknpEFEjj8JjMY-qg&s", Valid: true}, // arbitrary valid placeholder link
		Source:        db.MealPlanSourceAIGENERATED,
		IsCurrent:     true,
		IsRecommended: true,
		Items:         items,
	}

	txResult, err := server.store.CreateMealPlanTx(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	planResp := mealPlanResponseFromModel(txResult.MealPlan)

	var itemsResp []MealPlanItemResponse
	for _, item := range txResult.Items {
		iResp := MealPlanItemResponse{
			ID:         item.ID,
			MealPlanID: item.MealPlanID,
			MealTime:   string(item.MealTime),
			OrderNo:    item.OrderNo,
		}
		if item.FoodID.Valid {
			iResp.FoodID = item.FoodID.Int32
		}

		if item.DayNumber.Valid {
			iResp.DayNumber = &item.DayNumber.Int32
		}
		if item.QuantityMultiplier.Valid {
			iResp.QuantityMultiplier = &item.QuantityMultiplier.Float64
		}

		itemsResp = append(itemsResp, iResp)
	}

	if itemsResp == nil {
		itemsResp = []MealPlanItemResponse{}
	}

	planResp.Items = itemsResp

	ctx.JSON(http.StatusOK, planResp)
}
