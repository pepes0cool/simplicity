package api

import (
	"database/sql"
	"fmt"
	"log"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/johnfercher/maroto/v2"
	"github.com/johnfercher/maroto/v2/pkg/components/col"
	"github.com/johnfercher/maroto/v2/pkg/components/image"
	"github.com/johnfercher/maroto/v2/pkg/components/line"
	"github.com/johnfercher/maroto/v2/pkg/components/row"
	"github.com/johnfercher/maroto/v2/pkg/components/text"
	"github.com/johnfercher/maroto/v2/pkg/config"
	"github.com/johnfercher/maroto/v2/pkg/consts/align"
	"github.com/johnfercher/maroto/v2/pkg/consts/fontstyle"
	"github.com/johnfercher/maroto/v2/pkg/core"
	"github.com/johnfercher/maroto/v2/pkg/props"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/util"
	charts "github.com/vicanso/go-charts/v2"
)

type AdminListUsersRequest struct {
	PageID    int32        `form:"page_id" binding:"required,min=1"`
	PageSize  int32        `form:"page_size" binding:"required,min=5,max=100"`
	Role      *db.UserRole `form:"role"`
	Gender    *string      `form:"gender"`
	MinWeight *float64     `form:"min_weight"`
	MaxWeight *float64     `form:"max_weight"`
	MinHeight *float64     `form:"min_height"`
	MaxHeight *float64     `form:"max_height"`
	Goal      *db.UserGoal `form:"goal"`
}

// AdminListUsers godoc
// @Summary      Get all users (Admin only)
// @Description  Retrieves a paginated list of all users on the platform with optional filters
// @Tags         Admin
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        page_id    query     int  true  "Page number" minimum(1)
// @Param        page_size  query     int  true  "Items per page" minimum(5) maximum(100)
// @Param        role       query     string false  "Filter by role"
// @Param        gender     query     string false  "Filter by gender"
// @Param        min_weight query     number false  "Filter by minimum weight"
// @Param        max_weight query     number false  "Filter by maximum weight"
// @Param        min_height query     number false  "Filter by minimum height"
// @Param        max_height query     number false  "Filter by maximum height"
// @Param        goal       query     string false  "Filter by goal"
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

	if req.Role != nil {
		arg.Role = db.NullUserRole{UserRole: *req.Role, Valid: true}
	}
	if req.Gender != nil {
		arg.Gender = sql.NullString{String: *req.Gender, Valid: true}
	}
	if req.MinWeight != nil {
		arg.MinWeight = sql.NullFloat64{Float64: *req.MinWeight, Valid: true}
	}
	if req.MaxWeight != nil {
		arg.MaxWeight = sql.NullFloat64{Float64: *req.MaxWeight, Valid: true}
	}
	if req.MinHeight != nil {
		arg.MinHeight = sql.NullFloat64{Float64: *req.MinHeight, Valid: true}
	}
	if req.MaxHeight != nil {
		arg.MaxHeight = sql.NullFloat64{Float64: *req.MaxHeight, Valid: true}
	}
	if req.Goal != nil {
		arg.Goal = db.NullUserGoal{UserGoal: *req.Goal, Valid: true}
	}

	users, err := server.store.ListUsers(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	countArg := db.CountTotalUsersParams{
		Role:      arg.Role,
		Gender:    arg.Gender,
		MinWeight: arg.MinWeight,
		MaxWeight: arg.MaxWeight,
		MinHeight: arg.MinHeight,
		MaxHeight: arg.MaxHeight,
		Goal:      arg.Goal,
	}
	totalUsers, err := server.store.CountTotalUsers(ctx, countArg)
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
	totalUsers, err := server.store.CountTotalUsers(ctx, db.CountTotalUsersParams{})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	activeUsers, err := server.store.CountActiveUsers(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	dau, _ := server.store.GetDAU(ctx)
	mau, _ := server.store.GetMAU(ctx)
	retentionD1, _ := server.store.GetRetentionRate(ctx, "1")
	retentionD7, _ := server.store.GetRetentionRate(ctx, "7")
	retentionD30, _ := server.store.GetRetentionRate(ctx, "30")
	churnRate, _ := server.store.GetChurnRate(ctx)

	// Segments
	genderSeg, _ := server.store.GetGenderSegmentation(ctx)
	ageSeg, _ := server.store.GetAgeSegmentation(ctx)
	locSeg, _ := server.store.GetLocationSegmentation(ctx)
	goalSeg, _ := server.store.GetGoalSegmentation(ctx)

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Successfully retrieved statistics",
		Data: map[string]interface{}{
			"summary": map[string]interface{}{
				"total_users":          totalUsers,
				"active_users_30_days": activeUsers,
				"dau":                  dau,
				"mau":                  mau,
				"retention": map[string]float64{
					"day_1":  retentionD1.Float64,
					"day_7":  retentionD7.Float64,
					"day_30": retentionD30.Float64,
				},
				"churn_rate": churnRate.Float64,
			},
			"segments": map[string]interface{}{
				"gender":   genderSeg,
				"age":      ageSeg,
				"location": locSeg,
				"goals":    goalSeg,
			},
		},
	})
}

type AdminCreateFoodRequest struct {
	Name               string          `json:"name" binding:"required"`
	ImageUrl           *string         `json:"image_url"`
	Category           db.FoodCategory `json:"category" binding:"required,oneof=HOMEMADE RESTAURANT PACKAGED STREET_FOOD UNKNOWN"`
	Ingredients        []string        `json:"ingredients" binding:"required"`
	CookingMethod      *string         `json:"cooking_method"`
	PortionDescription []string        `json:"portion_description" binding:"required"`
	Calories           float64         `json:"calories" binding:"required,min=0"`
	ProteinG           float64         `json:"protein_g" binding:"required,min=0"`
	CarbsG             float64         `json:"carbs_g" binding:"required,min=0"`
	FatG               float64         `json:"fat_g" binding:"required,min=0"`
	IsPublic           bool            `json:"is_public"`
}

// AdminCreateFood godoc
// @Summary      Create a new food (Admin only)
// @Description  Allows administrators to create a new food entry in the global database.
// @Tags         Admin
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        food  body      AdminCreateFoodRequest   true  "Food details"
// @Success      201   {object}  ResponseAPI "Food created successfully"
// @Failure      400   {object}  ResponseAPI "Bad Request"
// @Failure      500   {object}  ResponseAPI "Internal Server Error"
// @Router       /api/admin/food [post]
func (server *Server) AdminCreateFood(ctx *gin.Context) {
	var req AdminCreateFoodRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	arg := db.CreateFoodParams{
		Name:               req.Name,
		Category:           db.NullFoodCategory{FoodCategory: req.Category, Valid: true},
		Ingredients:        req.Ingredients,
		PortionDescription: req.PortionDescription,
		Calories:           sql.NullFloat64{Float64: req.Calories, Valid: true},
		ProteinG:           sql.NullFloat64{Float64: req.ProteinG, Valid: true},
		CarbsG:             sql.NullFloat64{Float64: req.CarbsG, Valid: true},
		FatG:               sql.NullFloat64{Float64: req.FatG, Valid: true},
		CreatedBy:          sql.NullInt32{Int32: payload.User.ID, Valid: true},
		IsPublic:           sql.NullBool{Bool: req.IsPublic, Valid: true},
	}

	if req.ImageUrl != nil {
		arg.ImageUrl = sql.NullString{String: *req.ImageUrl, Valid: true}
	}
	if req.CookingMethod != nil {
		arg.CookingMethod = sql.NullString{String: *req.CookingMethod, Valid: true}
	}

	food, err := server.store.CreateFood(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "Food created successfully",
		Data: map[string]interface{}{
			"food": food,
		},
	})
}

// AdminDeleteFood godoc
// @Summary      Delete a food (Admin only)
// @Description  Allows administrators to delete a food entry.
// @Tags         Admin
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        id   path      int  true  "Food ID"
// @Success      200  {object}  ResponseAPI "Food deleted successfully"
// @Failure      400  {object}  ResponseAPI "Bad Request"
// @Failure      500  {object}  ResponseAPI "Internal Server Error"
// @Router       /api/admin/food/{id} [delete]
func (server *Server) AdminDeleteFood(ctx *gin.Context) {
	var req struct {
		ID int32 `uri:"id" binding:"required,min=1"`
	}
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	// 1. Fetch food to get image URL for cleanup
	food, err := server.store.GetFood(ctx, req.ID)
	if err == nil && food.ImageUrl.Valid {
		if key := extractObjectKey(food.ImageUrl.String); key != "" {
			if err := server.Cloud.S3Storage.DeleteFile(ctx, key); err != nil {
				log.Printf("failed to delete food image from cloud storage: %v", err)
			}
		}
	}

	err = server.store.DeleteFood(ctx, req.ID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Food deleted successfully",
	})
}

type AdminCreateExerciseMuscle struct {
	Role       db.MuscleRole     `json:"role" binding:"required,oneof=primary secondary stabilizer"`
	MuscleName db.MuscleNameEnum `json:"muscle_name" binding:"required"`
}

type AdminCreateExerciseInstruction struct {
	StepNo int32  `json:"step_no" binding:"required,min=1"`
	Text   string `json:"text" binding:"required"`
}

type AdminCreateExerciseImage struct {
	ImageUrl   string `json:"image_url" binding:"required,url"`
	PositionNo *int32 `json:"position_no"`
}

type AdminCreateExerciseRequest struct {
	ID           string                           `json:"id" binding:"required"`
	Name         string                           `json:"name" binding:"required"`
	Force        *db.ExerciseForce                `json:"force" binding:"omitempty,oneof=pull push hinge squat static carry lunge rotation other"`
	Level        *db.ExperienceLevel              `json:"level" binding:"omitempty,oneof=BEGINNER INTERMEDIATE EXPERT"`
	Mechanic     *db.ExerciseMechanic             `json:"mechanic" binding:"omitempty,oneof=compound isolation isometric plyometric"`
	Equipment    *db.ExerciseEquipment            `json:"equipment" binding:"omitempty,oneof='barbell' 'dumbbell' 'kettlebells' 'cable' 'machine' 'body only' 'bands' 'medicine ball' 'foam roll' 'e-z curl bar' 'exercise ball' 'other'"`
	Category     *db.ExerciseCategoryDetail       `json:"category" binding:"omitempty,oneof='strength' 'powerlifting' 'olympic weightlifting' 'strongman' 'cardio' 'plyometrics' 'stretching' 'bodybuilding'"`
	Muscles      []AdminCreateExerciseMuscle      `json:"muscles"`
	Instructions []AdminCreateExerciseInstruction `json:"instructions"`
	Images       []AdminCreateExerciseImage       `json:"images"`
}

// AdminCreateExercise godoc
// @Summary      Create a new exercise (Admin only)
// @Description  Allows administrators to create a new exercise with details including muscles, instructions, and images.
// @Tags         Admin
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        exercise  body      AdminCreateExerciseRequest   true  "Exercise details"
// @Success      201       {object}  ResponseAPI "Exercise created successfully"
// @Failure      400       {object}  ResponseAPI "Bad Request"
// @Failure      500       {object}  ResponseAPI "Internal Server Error"
// @Router       /api/admin/exercises [post]
func (server *Server) AdminCreateExercise(ctx *gin.Context) {
	var req AdminCreateExerciseRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	arg := db.CreateExerciseTxParams{
		CreateExerciseParams: db.CreateExerciseParams{
			ID:   req.ID,
			Name: req.Name,
		},
	}

	if req.Force != nil {
		arg.Force = db.NullExerciseForce{ExerciseForce: *req.Force, Valid: true}
	}
	if req.Level != nil {
		arg.Level = db.NullExperienceLevel{ExperienceLevel: *req.Level, Valid: true}
	}
	if req.Mechanic != nil {
		arg.Mechanic = db.NullExerciseMechanic{ExerciseMechanic: *req.Mechanic, Valid: true}
	}
	if req.Equipment != nil {
		arg.Equipment = db.NullExerciseEquipment{ExerciseEquipment: *req.Equipment, Valid: true}
	}
	if req.Category != nil {
		arg.Category = db.NullExerciseCategoryDetail{ExerciseCategoryDetail: *req.Category, Valid: true}
	}

	for _, m := range req.Muscles {
		arg.Muscles = append(arg.Muscles, db.AddExerciseMuscleParams{
			Role:       m.Role,
			MuscleName: m.MuscleName,
		})
	}

	for _, instr := range req.Instructions {
		arg.Instructions = append(arg.Instructions, db.AddExerciseInstructionParams{
			StepNo: instr.StepNo,
			Text:   instr.Text,
		})
	}

	for _, img := range req.Images {
		pos := sql.NullInt32{}
		if img.PositionNo != nil {
			pos = sql.NullInt32{Int32: *img.PositionNo, Valid: true}
		}
		arg.Images = append(arg.Images, db.AddExerciseImageParams{
			ImageUrl:   img.ImageUrl,
			PositionNo: pos,
		})
	}

	result, err := server.store.CreateExerciseTx(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "Exercise created successfully",
		Data: map[string]interface{}{
			"exercise": result,
		},
	})
}

// AdminDeleteExercise godoc
// @Summary      Delete an exercise (Admin only)
// @Description  Allows administrators to delete an exercise by its string slug/ID.
// @Tags         Admin
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        id   path      string  true  "Exercise ID (slug)"
// @Success      200  {object}  ResponseAPI "Exercise deleted successfully"
// @Failure      400  {object}  ResponseAPI "Bad Request"
// @Failure      500  {object}  ResponseAPI "Internal Server Error"
// @Router       /api/admin/exercises/{id} [delete]
func (server *Server) AdminDeleteExercise(ctx *gin.Context) {
	var req struct {
		ID string `uri:"id" binding:"required"`
	}
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	// 1. Fetch images to delete from cloud storage
	images, _ := server.store.GetExerciseImagesById(ctx, req.ID)
	for _, img := range images {
		if key := extractObjectKey(img.ImageUrl); key != "" {
			if err := server.Cloud.S3Storage.DeleteFile(ctx, key); err != nil {
				log.Printf("failed to delete exercise image from cloud storage: %v", err)
			}
		}
	}

	err := server.store.DeleteExercise(ctx, req.ID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Exercise deleted successfully",
	})
}

// AdminExportReportPDF godoc
// @Summary      Export platform statistics as PDF (Admin only)
// @Description  Generates and downloads a PDF report containing the platform's key performance metrics.
// @Tags         Admin
// @Produce      application/pdf
// @Security     BearerAuth
// @Success      200      {file}    binary               "PDF Report"
// @Failure      500      {object}  ResponseAPI          "Internal Server Error"
// @Router       /api/admin/report/pdf [get]
func (server *Server) AdminExportReportPDF(ctx *gin.Context) {
	// ── Fetch data ────────────────────────────────────────────────────────────
	totalUsers, _ := server.store.CountTotalUsers(ctx, db.CountTotalUsersParams{})
	activeUsers, _ := server.store.CountActiveUsers(ctx)
	dau, _ := server.store.GetDAU(ctx)
	mau, _ := server.store.GetMAU(ctx)
	retentionD1, _ := server.store.GetRetentionRate(ctx, "1")
	retentionD7, _ := server.store.GetRetentionRate(ctx, "7")
	retentionD30, _ := server.store.GetRetentionRate(ctx, "30")
	churnRate, _ := server.store.GetChurnRate(ctx)

	genderSeg, _ := server.store.GetGenderSegmentation(ctx)
	ageSeg, _ := server.store.GetAgeSegmentation(ctx)
	locSeg, _ := server.store.GetLocationSegmentation(ctx)
	goalSeg, _ := server.store.GetGoalSegmentation(ctx)

	// ── Colors ───────────────────────────────────────────────────────────────
	primary := &props.Color{Red: 30, Green: 58, Blue: 138}
	mute := &props.Color{Red: 100, Green: 116, Blue: 139}
	dark := &props.Color{Red: 15, Green: 23, Blue: 42}

	m := maroto.New(config.NewBuilder().WithPageNumber().Build())

	// Header
	m.AddRow(40, col.New(12).Add(
		text.New("Simplicity Platform", props.Text{Size: 24, Style: fontstyle.Bold, Align: align.Left, Color: primary, Top: 10}),
		text.New("Performance Report", props.Text{Size: 12, Align: align.Left, Color: mute, Top: 22}),
		text.New(fmt.Sprintf("Generated: %s", time.Now().Format("02 Jan 2006, 15:04")), props.Text{Size: 8, Align: align.Left, Color: mute, Top: 28}),
	))

	// Key Metrics
	addSectionHeader(m, "Key Metrics", primary, dark)

	engagementRatio := 0.0
	if mau > 0 {
		engagementRatio = float64(dau) / float64(mau) * 100
	}

	m.AddRows(
		row.New(38).Add(
			kpiComponent("Total Users", fmt.Sprintf("%d", totalUsers), "TOTAL", primary, dark, mute),
			kpiComponent("Active (30d)", fmt.Sprintf("%d", activeUsers), "ACTIVE", &props.Color{Red: 16, Green: 185, Blue: 129}, dark, mute),
			kpiComponent("Churn Rate", fmt.Sprintf("%.1f%%", churnRate.Float64), "CHURN", &props.Color{Red: 239, Green: 68, Blue: 68}, dark, mute),
		),
		row.New(38).Add(
			kpiComponent("Daily Active", fmt.Sprintf("%d", dau), "DAU", &props.Color{Red: 99, Green: 102, Blue: 141}, dark, mute),
			kpiComponent("Monthly Active", fmt.Sprintf("%d", mau), "MAU", &props.Color{Red: 245, Green: 158, Blue: 11}, dark, mute),
			kpiComponent("Engagement Ratio", fmt.Sprintf("%.1f%%", engagementRatio), "RATIO", &props.Color{Red: 16, Green: 185, Blue: 129}, dark, mute),
		),
	)

	// Retention + Charts
	addSectionHeader(m, "User Retention & Segmentation", primary, dark)

	// Retention Bar Chart
	retentionChartBytes := createRetentionBarChart([]float64{
		retentionD1.Float64, retentionD7.Float64, retentionD30.Float64,
	})

	m.AddRow(75, image.NewFromBytesCol(12, retentionChartBytes, "png", props.Rect{Center: true, Percent: 95}))

	// Segmentation Charts (2 per row)
	genderChart := createPieChart("Gender Distribution", genderSegToLabels(genderSeg), genderSegToValues(genderSeg))
	ageChart := createPieChart("Age Distribution", ageSegToLabels(ageSeg), ageSegToValues(ageSeg))

	m.AddRow(90,
		image.NewFromBytesCol(6, genderChart, "png", props.Rect{Center: true, Percent: 92}),
		image.NewFromBytesCol(6, ageChart, "png", props.Rect{Center: true, Percent: 92}),
	)

	locChart := createPieChart("Location Distribution", locSegToLabels(locSeg), locSegToValues(locSeg))
	goalChart := createPieChart("Goal Distribution", goalSegToLabels(goalSeg), goalSegToValues(goalSeg))

	m.AddRow(90,
		image.NewFromBytesCol(6, locChart, "png", props.Rect{Center: true, Percent: 92}),
		image.NewFromBytesCol(6, goalChart, "png", props.Rect{Center: true, Percent: 92}),
	)

	// Footer
	m.AddRow(20, col.New(12).Add(
		line.New(props.Line{Color: &props.Color{Red: 241, Green: 245, Blue: 249}, Thickness: 0.5}),
		text.New(fmt.Sprintf("Simplicity Admin Report • Confidential • %s", time.Now().Format("2006-01-02")),
			props.Text{Size: 8, Align: align.Center, Top: 6}),
	))

	// Generate PDF
	document, err := m.Generate()
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	ctx.Header("Content-Type", "application/pdf")
	ctx.Header("Content-Disposition", `attachment; filename="Simplicity_Admin_Report.pdf"`)
	ctx.Data(http.StatusOK, "application/pdf", document.GetBytes())
}

func createRetentionBarChart(values []float64) []byte {
	p, err := charts.BarRender(
		[][]float64{values},
		charts.TitleTextOptionFunc("User Retention Rates"),
		charts.XAxisDataOptionFunc([]string{"Day 1", "Day 7", "Day 30"}),
	)
	if err != nil {
		return []byte{}
	}
	buf, err := p.Bytes()
	if err != nil {
		return []byte{}
	}
	return buf
}

// createPieChart - Reusable for Gender, Age, Location, Goal
func createPieChart(title string, labels []string, values []float64) []byte {
	p, err := charts.PieRender(
		values,
		charts.TitleOptionFunc(charts.TitleOption{
			Text: title,
			Left: charts.PositionCenter,
			Top:  "10",
		}),
		charts.LegendOptionFunc(charts.LegendOption{
			Data: labels,
			Left: charts.PositionCenter,
			Top:  "40",
		}),
		charts.PaddingOptionFunc(charts.Box{
			Top:    20,
			Right:  50,
			Bottom: 20,
			Left:   50,
		}),
		charts.PieSeriesShowLabel(),
	)
	if err != nil {
		return []byte{}
	}
	buf, err := p.Bytes()
	if err != nil {
		return []byte{}
	}
	return buf
}

// ── Helper Components ────────────────────────────────────────────────────────

func addSectionHeader(m core.Maroto, title string, bgColor, textColor *props.Color) {
	m.AddRow(12,
		col.New(12).Add(
			text.New(title, props.Text{
				Size:  12,
				Style: fontstyle.Bold,
				Align: align.Left,
				Color: textColor,
				Top:   4,
			}),
			line.New(props.Line{Color: bgColor, Thickness: 0.5}),
		),
	)
}

func kpiComponent(title, value, label string, accentColor, valColor, titleColor *props.Color) core.Col {
	return col.New(4).Add(
		text.New(label, props.Text{Size: 8, Style: fontstyle.Bold, Color: accentColor, Top: 2}),
		text.New(value, props.Text{Size: 18, Style: fontstyle.Bold, Color: valColor, Top: 8}),
		text.New(title, props.Text{Size: 9, Color: titleColor, Top: 20}),
	)
}

func progressBarComponent(pct float64, fillColor, bgColor *props.Color) core.Component {
	// Since we can't easily return a Row as a Component to add inside a Col,
	// and Maroto v2 text has Top/Left, we will use a set of horizontal lines if we want simple visual.
	// Alternatively, we can use a single colored line.
	// For simplicity and to avoid nested Row issues, we return a single line that represents the "fill".
	return line.New(props.Line{Color: fillColor, Thickness: 3})
}

func segmentChartComponent(title string, labels []string, values []float64, barColor, mutedColor, darkColor *props.Color) core.Col {
	maxVal := 1.0
	for _, v := range values {
		if v > maxVal {
			maxVal = v
		}
	}

	components := []core.Component{
		text.New(title, props.Text{Size: 10, Style: fontstyle.Bold, Color: mutedColor, Top: 2}),
	}

	// Add rows for each bar (Horizontal Bar Chart style for better alignment in Maroto)
	for i, label := range labels {
		val := values[i]

		// In Maroto v2, adding rows inside a column is tricky without the right layout components.
		// Instead, we can use multiple text components with increasing 'Top' property.
		topOffset := 10.0 + float64(i)*8.0
		components = append(components,
			text.New(label, props.Text{Size: 7, Align: align.Left, Top: topOffset}),
			text.New(fmt.Sprintf("%.0f", val), props.Text{Size: 7, Align: align.Right, Top: topOffset}),
		)
		// Note: progressBar might need better positioning. For now, let's keep it simple.
	}

	return col.New(6).Add(components...)
}

// ── Segment Data Helpers ─────────────────────────────────────────────────────

func genderSegToLabels(seg []db.GetGenderSegmentationRow) []string {
	labels := make([]string, len(seg))
	for i, s := range seg {
		labels[i] = s.Gender
	}
	return labels
}

func genderSegToValues(seg []db.GetGenderSegmentationRow) []float64 {
	values := make([]float64, len(seg))
	for i, s := range seg {
		values[i] = float64(s.Count)
	}
	return values
}

func ageSegToLabels(seg []db.GetAgeSegmentationRow) []string {
	labels := make([]string, len(seg))
	for i, s := range seg {
		labels[i] = s.AgeRange
	}
	return labels
}

func ageSegToValues(seg []db.GetAgeSegmentationRow) []float64 {
	values := make([]float64, len(seg))
	for i, s := range seg {
		values[i] = float64(s.Count)
	}
	return values
}

func locSegToLabels(seg []db.GetLocationSegmentationRow) []string {
	labels := make([]string, len(seg))
	for i, s := range seg {
		labels[i] = s.Region
	}
	return labels
}

func locSegToValues(seg []db.GetLocationSegmentationRow) []float64 {
	values := make([]float64, len(seg))
	for i, s := range seg {
		values[i] = float64(s.Count)
	}
	return values
}

func goalSegToLabels(seg []db.GetGoalSegmentationRow) []string {
	labels := make([]string, len(seg))
	for i, s := range seg {
		labels[i] = string(s.Goal)
	}
	return labels
}

func goalSegToValues(seg []db.GetGoalSegmentationRow) []float64 {
	values := make([]float64, len(seg))
	for i, s := range seg {
		values[i] = float64(s.Count)
	}
	return values
}
