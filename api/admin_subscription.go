package api

import (
	"database/sql"
	"errors"
	"net/http"
	"time"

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
	Name         string   `json:"name" binding:"required"`
	Price        *float64 `json:"price" binding:"required,gte=0"`
	BillingCycle string   `json:"billing_cycle" binding:"required,oneof=MONTHLY YEARLY LIFETIME"`
	Features     []string `json:"features"`
}

func isSupportedBillingCycle(value string) bool {
	switch value {
	case "MONTHLY", "YEARLY", "LIFETIME":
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

	arg := db.CreatePlanParams{
		Name:         req.Name,
		Price:        *req.Price,
		BillingCycle: req.BillingCycle,
		Features:     req.Features,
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

type listPlanSubscribersRequest struct {
	ID       int32 `uri:"id" binding:"required,min=1"`
	PageID   int32 `form:"page_id" binding:"required,min=1"`
	PageSize int32 `form:"page_size" binding:"required,min=5,max=100"`
}

func (server *Server) listPlanSubscribers(ctx *gin.Context) {
	var req listPlanSubscribersRequest
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	plan, err := server.store.GetPlan(ctx, req.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, errorResponse(errors.New("plan not found")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	now := time.Now().UTC()
	nowArg := sql.NullTime{Time: now, Valid: true}
	total, err := server.store.CountActiveSubscriptionsByPlan(ctx, db.CountActiveSubscriptionsByPlanParams{
		PlanID: req.ID,
		NowTs:  nowArg,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	subscribers, err := server.store.ListActiveSubscriptionsByPlan(ctx, db.ListActiveSubscriptionsByPlanParams{
		PlanID:      req.ID,
		NowTs:       nowArg,
		LimitCount:  int64(req.PageSize),
		OffsetCount: int64((req.PageID - 1) * req.PageSize),
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	totalPages := int(total) / int(req.PageSize)
	if int(total)%int(req.PageSize) != 0 {
		totalPages++
	}

	ctx.JSON(http.StatusOK, gin.H{
		"plan":           plan,
		"subscribers":    subscribers,
		"total_active":   total,
		"total_pages":    totalPages,
		"page_id":        req.PageID,
		"page_size":      req.PageSize,
		"counted_at_utc": now,
	})
}

type grantPlanToUserRequestURI struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

type grantPlanToUserRequestBody struct {
	UserID       int32  `json:"user_id" binding:"required,min=1"`
	DurationDays *int32 `json:"duration_days" binding:"omitempty,min=1"`
}

func (server *Server) grantPlanToUser(ctx *gin.Context) {
	var uriReq grantPlanToUserRequestURI
	if err := ctx.ShouldBindUri(&uriReq); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	var body grantPlanToUserRequestBody
	if err := ctx.ShouldBindJSON(&body); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	plan, err := server.store.GetPlan(ctx, uriReq.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, errorResponse(errors.New("plan not found")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	user, err := server.store.GetUserById(ctx, body.UserID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, errorResponse(errors.New("user not found")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	existing, err := server.store.GetActiveSubscriptionByUserAndPlan(ctx, db.GetActiveSubscriptionByUserAndPlanParams{
		UserID: body.UserID,
		PlanID: uriReq.ID,
	})
	if err == nil {
		ctx.JSON(http.StatusConflict, gin.H{
			"error":        "user already has an active subscription for this plan",
			"subscription": existing,
		})
		return
	}
	if err != nil && !errors.Is(err, sql.ErrNoRows) {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	now := time.Now().UTC()
	endDate := calculateSubscriptionEndDate(plan.BillingCycle, now)
	if body.DurationDays != nil {
		endDate = now.AddDate(0, 0, int(*body.DurationDays))
	}

	subscription, err := server.store.CreateSubscription(ctx, db.CreateSubscriptionParams{
		UserID:    body.UserID,
		PlanID:    uriReq.ID,
		StartDate: now,
		EndDate: sql.NullTime{
			Time:  endDate,
			Valid: true,
		},
		Status:    db.SubscriptionStatusACTIVE,
		AutoRenew: false,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusCreated, gin.H{
		"subscription": subscription,
		"plan":         plan,
		"user":         NewUserResponse(user),
	})
}

type updatePlanRequestURI struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

type UpdatePlanRequestBody struct {
	Name         *string  `json:"name"`
	Price        *float64 `json:"price"`
	BillingCycle *string  `json:"billing_cycle"`
	Features     []string `json:"features"`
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
