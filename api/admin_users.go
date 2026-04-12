package api

import (
	"database/sql"
	"fmt"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/util"
)

type AdminListUsersRequest struct {
	PageID   int32 `form:"page_id" binding:"required,min=1"`
	PageSize int32 `form:"page_size" binding:"required,min=5,max=100"`
}

// AdminListUsers godoc
// @Summary      Get all users (Admin only)
// @Description  Retrieves a paginated list of all users on the platform
// @Tags         Admin
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        page_id    query     int  true  "Page number" minimum(1)
// @Param        page_size  query     int  true  "Items per page" minimum(5) maximum(100)
// @Success      200  {object}  ResponseAPI        "Successfully retrieved users"
// @Failure      400  {object}  ResponseAPI        "Bad Request"
// @Failure      500  {object}  ResponseAPI        "Internal Server Error"
// @Router       /api/admin/users [get]
func (server *Server) AdminListUsers(ctx *gin.Context) {
	var req AdminListUsersRequest
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	arg := db.ListUsersParams{
		LimitCount:  req.PageSize,
		OffsetCount: (req.PageID - 1) * req.PageSize,
	}

	users, err := server.store.ListUsers(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	totalUsers, err := server.store.CountTotalUsers(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	// Calculate total pages
	totalPages := int(totalUsers) / int(req.PageSize)
	if int(totalUsers)%int(req.PageSize) != 0 {
		totalPages++
	}

	resUsers := make([]UserResponse, 0, len(users))
	for _, user := range users {
		resUsers = append(resUsers, NewUserResponse(user))
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"users":       resUsers,
			"total_users": totalUsers,
			"total_pages": totalPages,
			"page_id":     req.PageID,
			"page_size":   req.PageSize,
		},
	})
}

// AdminListActiveUsers godoc
// @Summary      Get active users (Admin only)
// @Description  Retrieves a paginated list of actively involved users in the past 30 days
// @Tags         Admin
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        page_id    query     int  true  "Page number" minimum(1)
// @Param        page_size  query     int  true  "Items per page" minimum(5) maximum(100)
// @Success      200  {object}  ResponseAPI        "Successfully retrieved users"
// @Failure      400  {object}  ResponseAPI        "Bad Request"
// @Failure      500  {object}  ResponseAPI        "Internal Server Error"
// @Router       /api/admin/users/active [get]
func (server *Server) AdminListActiveUsers(ctx *gin.Context) {
	var req AdminListUsersRequest
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	arg := db.ListActiveUsersParams{
		LimitCount:  req.PageSize,
		OffsetCount: (req.PageID - 1) * req.PageSize,
	}

	users, err := server.store.ListActiveUsers(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	totalActive, err := server.store.CountActiveUsers(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	totalPages := int(totalActive) / int(req.PageSize)
	if int(totalActive)%int(req.PageSize) != 0 {
		totalPages++
	}

	resUsers := make([]UserResponse, 0, len(users))
	for _, user := range users {
		resUsers = append(resUsers, NewUserResponse(user))
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"users":        resUsers,
			"total_active": totalActive,
			"total_pages":  totalPages,
			"page_id":      req.PageID,
			"page_size":    req.PageSize,
		},
	})
}

type AdminCreateUserRequest struct {
	FirstName   string        `json:"first_name" binding:"required" example:"John"`
	LastName    string        `json:"last_name" binding:"required" example:"Doe"`
	Email       string        `json:"email" binding:"required,email_validation" example:"john.doe@example.com"`
	Password    string        `json:"password" binding:"required,min=8" example:"password123"`
	Gender      string        `json:"gender" binding:"required" example:"male"`
	DateOfBirth time.Time     `json:"date_of_birth" binding:"required" example:"1995-10-15" time_format:"2006-01-02"`
	HeightCm    float64       `json:"height_cm" binding:"required" example:"180.5"`
	WeightKg    float64       `json:"weight_kg" binding:"required" example:"70.0"`
	Role        db.UserRole   `json:"role" binding:"required,oneof=TRAINER NUTRITIONIST USER STAFF" example:"USER"`
	Goals       []db.UserGoal `json:"goals" binding:"required"`
	ActiveType  db.ActiveType `json:"active_type" binding:"required" example:"VERY_ACTIVE"`
	Latitude    *float64      `json:"latitude" example:"40.7128"`
	Longitude   *float64      `json:"longitude" example:"-74.0060"`
}

// AdminCreateUser godoc
// @Summary      Create a new user manually (Admin only)
// @Description  Creates an account bypassing the standard OTP flow. Can set any role.
// @Tags         Admin
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        user  body      AdminCreateUserRequest   true  "User registration details"
// @Success      201   {object}  ResponseAPI "Successful registration response"
// @Failure      400   {object}  ResponseAPI "Bad Request - validation error"
// @Failure      409   {object}  ResponseAPI "Conflict - email exists"
// @Failure      500   {object}  ResponseAPI "Server error"
// @Router       /api/admin/users [post]
func (server *Server) AdminCreateUser(ctx *gin.Context) {
	var req AdminCreateUserRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	_, err := server.store.GetUserByMail(ctx, req.Email)
	if err == nil {
		ctx.JSON(http.StatusConflict, gin.H{"error": "This email is already registered."})
		return
	}
	if err != nil && err != sql.ErrNoRows {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	normalizeActiveType, err := util.NormalizeActiveType(req.ActiveType)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	normalizeGoals, err := util.NormalizeGoals(req.Goals)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	hashedPassword, err := util.HashPassword(req.Password)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to hash password"})
		return
	}

	var location interface{}
	if req.Latitude != nil && req.Longitude != nil {
		location = fmt.Sprintf("SRID=4326;POINT(%f %f)", *req.Longitude, *req.Latitude)
	}

	user, err := server.store.CreateUser(ctx, db.CreateUserParams{
		FirstName:    req.FirstName,
		LastName:     req.LastName,
		Email:        req.Email,
		PasswordHash: hashedPassword,
		Gender:       req.Gender,
		DateOfBirth:  req.DateOfBirth,
		HeightCm:     req.HeightCm,
		WeightKg:     req.WeightKg,
		Role:         req.Role,
		Goals:        normalizeGoals,
		ActiveType:   normalizeActiveType,
		Location:     location,
	})

	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "User created successfully",
		Data: map[string]interface{}{
			"user": NewUserResponse(user),
		},
	})
}

// AdminGetStatistics godoc
// @Summary      Get platform statistics (Admin only)
// @Description  Retrieves statistics like total users, active users and new users.
// @Tags         Admin
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Success      200     {object}  ResponseAPI        "Statistics payload"
// @Failure      500     {object}  ResponseAPI "Internal Server Error"
// @Router       /api/admin/statistics [get]
func (server *Server) AdminGetStatistics(ctx *gin.Context) {
	totalUsers, err := server.store.CountTotalUsers(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	activeUsers, err := server.store.CountActiveUsers(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	newUsers7Days, err := server.store.CountNewUsersLastDays(ctx, "7")
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	newUsers30Days, err := server.store.CountNewUsersLastDays(ctx, "30")
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Successfully retrieved statistics",
		Data: map[string]interface{}{
			"total_users":          totalUsers,
			"active_users_30_days": activeUsers,
			"new_users_7_days":     newUsers7Days,
			"new_users_30_days":    newUsers30Days,
		},
	})
}
