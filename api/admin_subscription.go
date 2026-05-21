package api

import (
	"database/sql"
	"errors"
	"net/http"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type CreateFeatureRequest struct {
	MachineName string `json:"machine_name" binding:"required"`
	DisplayName string `json:"display_name" binding:"required"`
	Description string `json:"description" binding:"required"`
}

// @Summary Create a new subscription feature
// @Description Allows admin to create a new subscription feature
// @Tags admin
// @Accept json
// @Produce json
// @Param feature body createFeatureRequest true "Feature Details"
// @Success 201 {object} db.SubscriptionFeature
// @Failure 400 {object} errorResponse
// @Failure 401 {object} errorResponse
// @Failure 403 {object} errorResponse
// @Failure 500 {object} errorResponse
// @Router /admin/features [post]
func (server *Server) createFeature(ctx *gin.Context) {
	var req CreateFeatureRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	arg := db.CreateSubscriptionFeatureParams{
		MachineName: req.MachineName,
		DisplayName: req.DisplayName,
		Description: req.Description,
	}

	feature, err := server.store.CreateSubscriptionFeature(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusCreated, feature)
}

// @Summary List all subscription features
// @Description Allows admin to list all subscription features
// @Tags admin
// @Accept json
// @Produce json
// @Success 200 {array} db.SubscriptionFeature
// @Failure 401 {object} errorResponse
// @Failure 403 {object} errorResponse
// @Failure 500 {object} errorResponse
// @Router /admin/features [get]
func (server *Server) listFeatures(ctx *gin.Context) {
	features, err := server.store.ListSubscriptionFeatures(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, features)
}

func (server *Server) DeleteFeature(ctx *gin.Context) {
	machineName := ctx.Param("machine_name")
	if machineName == "" {
		ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("machine_name is required")))
		return
	}
	_, err := server.store.GetSubscriptionFeature(ctx, machineName)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, errorResponse(errors.New("feature not found")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	err = server.store.DeleteSubscriptionFeature(ctx, machineName)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	ctx.JSON(http.StatusOK, gin.H{"message": "Feature deleted successfully"})
}

type CreatePlanRequest struct {
	Name           string   `json:"name" binding:"required"`
	Price          *float64 `json:"price" binding:"required,gte=0"`
	BillingCycle   string   `json:"billing_cycle" binding:"required,oneof=MONTHLY YEARLY LIFETIME"`
	Features       []string `json:"features"`
	Description    string   `json:"description"`
	Currency       string   `json:"currency"`
	DisplayOrder   *int32   `json:"display_order"`
	HighlightBadge string   `json:"highlight_badge"`
	IsActive       *bool    `json:"is_active"`
}

func isSupportedBillingCycle(value string) bool {
	switch value {
	case "MONTHLY", "YEARLY", "LIFETIME":
		return true
	default:
		return false
	}
}

func isSupportedPlanCurrency(value string) bool {
	switch value {
	case "USD", "VND":
		return true
	default:
		return false
	}
}

// @Summary Create a new subscription plan
// @Description Allows admin to create a new subscription plan with specific features
// @Tags admin
// @Accept json
// @Produce json
// @Param plan body createPlanRequest true "Plan Details"
// @Success 201 {object} db.Plan
// @Failure 400 {object} errorResponse
// @Failure 401 {object} errorResponse
// @Failure 403 {object} errorResponse
// @Failure 500 {object} errorResponse
// @Router /admin/plans [post]
func (server *Server) createPlan(ctx *gin.Context) {
	var req CreatePlanRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	if len(req.Features) > 0 {
		allExist, err := server.store.CheckSubscriptionFeaturesExist(ctx, req.Features)
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		if !allExist {
			ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("one or more features are invalid or do not exist")))
			return
		}
	}

	currency := req.Currency
	if currency == "" {
		currency = "USD"
	}
	if !isSupportedPlanCurrency(currency) {
		ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("currency must be one of USD, VND")))
		return
	}

	displayOrder := int32(0)
	if req.DisplayOrder != nil {
		displayOrder = *req.DisplayOrder
	}

	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}

	arg := db.CreatePlanParams{
		Name:           req.Name,
		Price:          *req.Price,
		BillingCycle:   req.BillingCycle,
		Features:       req.Features,
		Description:    req.Description,
		Currency:       currency,
		DisplayOrder:   displayOrder,
		HighlightBadge: req.HighlightBadge,
		IsActive:       isActive,
	}

	plan, err := server.store.CreatePlan(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusCreated, plan)
}

type listPlansRequest struct {
	PageID   int32 `form:"page_id" binding:"required,min=1"`
	PageSize int32 `form:"page_size" binding:"required,min=5,max=100"`
}

// @Summary List all subscription plans
// @Description Allows admin to list all subscription plans
// @Tags admin
// @Accept json
// @Produce json
// @Param page_id query int true "Page ID"
// @Param page_size query int true "Page Size"
// @Success 200 {array} db.Plan
// @Failure 400 {object} errorResponse
// @Failure 401 {object} errorResponse
// @Failure 403 {object} errorResponse
// @Failure 500 {object} errorResponse
// @Router /admin/plans [get]
func (server *Server) listPlans(ctx *gin.Context) {
	var req listPlansRequest
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	arg := db.ListPlansParams{
		Limit:  int64(req.PageSize),
		Offset: int64((req.PageID - 1) * req.PageSize),
	}

	plans, err := server.store.ListPlans(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, plans)
}

type updatePlanRequestURI struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

type UpdatePlanRequestBody struct {
	Name           *string  `json:"name"`
	Price          *float64 `json:"price"`
	BillingCycle   *string  `json:"billing_cycle"`
	Features       []string `json:"features"`
	Description    *string  `json:"description"`
	Currency       *string  `json:"currency"`
	DisplayOrder   *int32   `json:"display_order"`
	HighlightBadge *string  `json:"highlight_badge"`
	IsActive       *bool    `json:"is_active"`
}

// @Summary Update an existing subscription plan
// @Description Allows admin to update a subscription plan
// @Tags admin
// @Accept json
// @Produce json
// @Param id path int true "Plan ID"
// @Param plan body updatePlanRequestBody true "Plan Details"
// @Success 200 {object} db.Plan
// @Failure 400 {object} errorResponse
// @Failure 401 {object} errorResponse
// @Failure 403 {object} errorResponse
// @Failure 404 {object} errorResponse
// @Failure 500 {object} errorResponse
// @Router /admin/plans/{id} [put]
func (server *Server) updatePlan(ctx *gin.Context) {
	var reqURI updatePlanRequestURI
	if err := ctx.ShouldBindUri(&reqURI); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	var reqBody UpdatePlanRequestBody
	if err := ctx.ShouldBindJSON(&reqBody); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	if reqBody.Features != nil && len(reqBody.Features) > 0 {
		allExist, err := server.store.CheckSubscriptionFeaturesExist(ctx, reqBody.Features)
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		if !allExist {
			ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("one or more features are invalid or do not exist")))
			return
		}
	}
	if reqBody.BillingCycle != nil && !isSupportedBillingCycle(*reqBody.BillingCycle) {
		ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("billing_cycle must be one of MONTHLY, YEARLY, LIFETIME")))
		return
	}
	if reqBody.Currency != nil && !isSupportedPlanCurrency(*reqBody.Currency) {
		ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("currency must be one of USD, VND")))
		return
	}

	arg := db.UpdatePlanParams{
		ID: reqURI.ID,
	}

	if reqBody.Name != nil {
		arg.Name = sql.NullString{String: *reqBody.Name, Valid: true}
	}
	if reqBody.Price != nil {
		arg.Price = sql.NullFloat64{Float64: *reqBody.Price, Valid: true}
	}
	if reqBody.BillingCycle != nil {
		arg.BillingCycle = sql.NullString{String: *reqBody.BillingCycle, Valid: true}
	}
	if reqBody.Features != nil {
		arg.Features = reqBody.Features
	}
	if reqBody.Description != nil {
		arg.Description = sql.NullString{String: *reqBody.Description, Valid: true}
	}
	if reqBody.Currency != nil {
		arg.Currency = sql.NullString{String: *reqBody.Currency, Valid: true}
	}
	if reqBody.DisplayOrder != nil {
		arg.DisplayOrder = sql.NullInt32{Int32: *reqBody.DisplayOrder, Valid: true}
	}
	if reqBody.HighlightBadge != nil {
		arg.HighlightBadge = sql.NullString{String: *reqBody.HighlightBadge, Valid: true}
	}
	if reqBody.IsActive != nil {
		arg.IsActive = sql.NullBool{Bool: *reqBody.IsActive, Valid: true}
	}

	plan, err := server.store.UpdatePlan(ctx, arg)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) || err.Error() == "no rows in result set" {
			ctx.JSON(http.StatusNotFound, errorResponse(err))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, plan)
}

type deletePlanRequestURI struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

// @Summary Delete an existing subscription plan
// @Description Allows admin to delete a subscription plan
// @Tags admin
// @Accept json
// @Produce json
// @Param id path int true "Plan ID"
// @Success 200 {object} map[string]string
// @Failure 400 {object} errorResponse
// @Failure 401 {object} errorResponse
// @Failure 403 {object} errorResponse
// @Failure 500 {object} errorResponse
// @Router /admin/plans/{id} [delete]
func (server *Server) deletePlan(ctx *gin.Context) {
	var reqURI deletePlanRequestURI
	if err := ctx.ShouldBindUri(&reqURI); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	err := server.store.DeletePlan(ctx, reqURI.ID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, gin.H{"status": "success", "message": "plan deleted"})
}

type listPlanSubscribersRequestURI struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

type listPlanSubscribersRequest struct {
	PageID   int32 `form:"page_id" binding:"required,min=1"`
	PageSize int32 `form:"page_size" binding:"required,min=5,max=100"`
}

// @Summary List subscribers for a plan
// @Description Allows admin to view active subscribers for a specific plan
// @Tags admin
// @Accept json
// @Produce json
// @Param id path int true "Plan ID"
// @Param page_id query int true "Page ID"
// @Param page_size query int true "Page Size"
// @Success 200 {object} map[string]interface{}
// @Failure 400 {object} errorResponse
// @Failure 401 {object} errorResponse
// @Failure 403 {object} errorResponse
// @Failure 500 {object} errorResponse
// @Router /admin/plans/{id}/subscribers [get]
func (server *Server) listPlanSubscribers(ctx *gin.Context) {
	var reqURI listPlanSubscribersRequestURI
	if err := ctx.ShouldBindUri(&reqURI); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	var req listPlanSubscribersRequest
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	arg := db.AdminListPlanSubscribersParams{
		PlanID:      reqURI.ID,
		LimitCount:  int32(req.PageSize),
		OffsetCount: int32((req.PageID - 1) * req.PageSize),
	}

	subscribers, err := server.store.AdminListPlanSubscribers(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	totalCount, err := server.store.AdminCountPlanSubscribers(ctx, reqURI.ID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	totalPages := (totalCount + int64(req.PageSize) - 1) / int64(req.PageSize)

	// ensure empty array instead of null
	if subscribers == nil {
		subscribers = []db.AdminListPlanSubscribersRow{}
	}

	ctx.JSON(http.StatusOK, gin.H{
		"subscribers":  subscribers,
		"total_active": totalCount,
		"total_pages":  totalPages,
	})
}
