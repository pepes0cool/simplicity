package api

import (
	"database/sql"
	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"net/http"
	"time"
)

type exerciseInput struct {
	ExerciseID  string `json:"exercise_id" binding:"required"`
	OrderNo     int32  `json:"order_no" binding:"required,min=1"`
	Sets        int32  `json:"sets" binding:"required,min=1"`
	Reps        int32  `json:"reps" binding:"required,min=1"`
	MinReps     int32  `json:"min_reps" binding:"required,min=1"`
	MaxReps     int32  `json:"max_reps" binding:"required,min=1"`
	RestSeconds int32  `json:"rest_seconds" binding:"required,min=0"`
	Tempo       string `json:"tempo"`
	Unilateral  bool   `json:"unilateral"`
}

type createWorkoutRequest struct {
	Title          string          `json:"title" binding:"required"`
	Description    string          `json:"description" binding:"required"`
	Difficulty     string          `json:"difficulty" binding:"required,oneof=BEGINNER INTERMEDIATE ADVANCED"`
	Category       string          `json:"category" binding:"required,oneof=CARDIO STRENGTH YOGA HIIT PILATES MOBILITY"`
	DurationMin    int32           `json:"duration_min" binding:"required,min=1"`
	CreatedFor     *int32          `json:"created_for,omitempty"`
	CaloriesBurned int32           `json:"calories_burned" binding:"required,min=0"`
	Published      bool            `json:"published"`
	Exercises      []exerciseInput `json:"exercises" binding:"required,min=1,dive"`
	ImageUrl       string          `json:"image_url"`
}
type workoutResponse struct {
	ID             int32                    `json:"id"`
	Title          string                   `json:"title"`
	Description    string                   `json:"description"`
	Difficulty     string                   `json:"difficulty"`
	Category       string                   `json:"category"`
	DurationMin    int32                    `json:"duration_min"`
	CaloriesBurned int32                    `json:"calories_burned"`
	CreatedBy      int32                    `json:"created_by"`
	CreatedFor     int32                    `json:"created_for,omitempty"`
	Published      bool                     `json:"published"`
	ImageUrl       string                   `json:"image_url"`
	CreatedAt      time.Time                `json:"created_at"`
	Exercises      []workoutExerciseDetails `json:"exercises,omitempty"`
}
type workoutExerciseDetails struct {
	ExerciseID  string `json:"exercise_id"`
	OrderNo     int32  `json:"order_no"`
	Sets        int32  `json:"sets"`
	Reps        int32  `json:"reps"`
	MinReps     int32  `json:"min_reps"`
	MaxReps     int32  `json:"max_reps"`
	RestSeconds int32  `json:"rest_seconds"`
	Tempo       string `json:"tempo,omitempty"`
	Unilateral  bool   `json:"unilateral"`
}

func (server *Server) createWorkout(ctx *gin.Context) {
	var req createWorkoutRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	userID := payload.User.ID
	var nullCreatedFor sql.NullInt32
	if req.CreatedFor != nil {
		if payload.User.Role != db.UserRoleTRAINER {
			ctx.JSON(http.StatusForbidden, gin.H{"error": "only trainers can create workouts for other users"})
			return
		}
		if *req.CreatedFor == userID {
			ctx.JSON(http.StatusBadRequest, gin.H{"error": "cannot set created_for to yourself"})
			return
		}
		nullCreatedFor = sql.NullInt32{Int32: *req.CreatedFor, Valid: true}
	}
	if req.Published == true && payload.User.Role != db.UserRoleTRAINER {
		ctx.JSON(http.StatusForbidden, gin.H{"error": "only trainers can publish workouts"})
		return
	}
	for i, ex := range req.Exercises {
		if ex.MinReps > ex.MaxReps {
			ctx.JSON(http.StatusBadRequest, gin.H{
				"error":          "min_reps cannot be greater than max_reps",
				"exercise_index": i,
			})
			return
		}
	}

	// Fallback image to avoid NOT NULL constraint issues.
	imageURL := req.ImageUrl
	if imageURL == "" {
		imageURL = "https://via.placeholder.com/800x600.png?text=Workout"
	}

	exercises := make([]db.ExerciseInput, len(req.Exercises))
	for i, ex := range req.Exercises {
		exercises[i] = db.ExerciseInput{
			ExerciseID:  ex.ExerciseID,
			OrderNo:     ex.OrderNo,
			Sets:        ex.Sets,
			Reps:        ex.Reps,
			MinReps:     ex.MinReps,
			MaxReps:     ex.MaxReps,
			RestSeconds: ex.RestSeconds,
			Tempo:       ex.Tempo,
			Unilateral:  ex.Unilateral,
		}
	}

	arg := db.CreateWorkoutRequest{
		Title:          req.Title,
		Description:    req.Description,
		Difficulty:     req.Difficulty,
		Category:       req.Category,
		DurationMin:    req.DurationMin,
		CaloriesBurned: req.CaloriesBurned,
		CreatedBy:      userID,
		CreatedFor:     nullCreatedFor,
		Published:      req.Published,
		Exercises:      exercises,
		ImageUrl:       imageURL,
	}

	workout, err := server.store.CreateWorkoutTx(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	rsp := workoutResponse{
		ID:             workout.ID,
		Title:          workout.Title,
		Description:    workout.Description,
		Difficulty:     string(workout.Difficulty),
		Category:       string(workout.Category),
		DurationMin:    workout.DurationMin,
		CaloriesBurned: workout.CaloriesBurned,
		CreatedBy:      workout.CreatedBy,
		CreatedFor:     workout.CreatedFor.Int32,
		Published:      workout.Published,
		ImageUrl:       workout.ImageUrl,
		CreatedAt:      time.Now(),
	}

	ctx.JSON(http.StatusCreated, rsp)
}

type listWorkoutsRequest struct {
	PageNumber  int64   `form:"page_id" binding:"required,min=1"`
	PageSize    int64   `form:"page_size" binding:"required,min=5,max=50"`
	IsPublished *bool   `form:"is_published" binding:"required"`
	SortBy      string  `form:"sort_by" binding:"omitempty,oneof=newest likes dislikes"`
	Difficulty  *string `form:"difficulty" binding:"omitempty,oneof=BEGINNER INTERMEDIATE ADVANCED"`
	Category    *string `form:"category" binding:"omitempty,oneof=CARDIO STRENGTH YOGA HIIT PILATES MOBILITY"`
	MinCalories *int32  `form:"min_calories" binding:"omitempty,min=0"`
	MaxCalories *int32  `form:"max_calories" binding:"omitempty,min=0"`
	TargetUser  *int32  `form:"created_for" binding:"omitempty,min=1"`
}

func (server *Server) listWorkouts(ctx *gin.Context) {
	var req listWorkoutsRequest
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	sortBy := req.SortBy
	if sortBy == "" {
		sortBy = "newest"
	}

	arg := db.ListWorkoutsParams{
		IsPublished: *req.IsPublished,
		UserID:      sql.NullInt32{Int32: payload.User.ID, Valid: true},
		SortBy:      sortBy,
		Limit:       req.PageSize,
		Offset:      (req.PageNumber - 1) * req.PageSize,
	}

	if req.MinCalories != nil {
		arg.MinCalories = sql.NullInt32{Int32: *req.MinCalories, Valid: true}
	}
	if req.MaxCalories != nil {
		arg.MaxCalories = sql.NullInt32{Int32: *req.MaxCalories, Valid: true}
	}
	if req.TargetUser != nil {
		if payload.User.Role != db.UserRoleTRAINER {
			ctx.JSON(http.StatusForbidden, gin.H{"error": "only trainers can view list workouts for other users"})
			return
		}
		arg.TargetUser = sql.NullInt32{Int32: *req.TargetUser, Valid: true}
	}

	if req.Difficulty != nil {
		arg.Difficulty = db.NullDifficultyLevel{
			DifficultyLevel: db.DifficultyLevel(*req.Difficulty),
			Valid:           true,
		}
	}
	if req.Category != nil {
		arg.Category = db.NullWorkoutCategory{
			WorkoutCategory: db.WorkoutCategory(*req.Category),
			Valid:           true,
		}
	}

	workouts, err := server.store.ListWorkouts(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if workouts == nil {
		ctx.JSON(http.StatusOK, gin.H{"workouts": []workoutResponse{}})
	}

	ctx.JSON(http.StatusOK, workouts)
}

type startSessionRequest struct {
	WorkoutID int32 `json:"workout_id" binding:"required,min=1"`
}

func (server *Server) StartWorkoutSession(ctx *gin.Context) {
	var req startSessionRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	arg := db.StartSessionParams{
		UserID:    payload.User.ID,
		WorkoutID: req.WorkoutID,
	}

	result, err := server.store.StartWorkoutSessionTx(ctx, arg)
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "workout not found or you do not have permission to start it"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusCreated, result)
}
