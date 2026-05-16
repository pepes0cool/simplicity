package api

import (
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/lib/pq"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/sqlc-dev/pqtype"
)

type ExerciseInput struct {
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

type CreateWorkoutRequest struct {
	Title          string          `json:"title" binding:"required"`
	Description    string          `json:"description" binding:"required"`
	Difficulty     string          `json:"difficulty" binding:"required,oneof=BEGINNER INTERMEDIATE ADVANCED"`
	Category       string          `json:"category" binding:"required,oneof=CARDIO STRENGTH YOGA HIIT PILATES MOBILITY"`
	DurationMin    int32           `json:"duration_min" binding:"required,min=1"`
	CreatedFor     *int32          `json:"created_for,omitempty"`
	CaloriesBurned int32           `json:"calories_burned" binding:"required,min=0"`
	Published      bool            `json:"published"`
	Exercises      []ExerciseInput `json:"exercises" binding:"required,min=1,dive"`
	ImageUrl       string          `json:"image_url"`
}
type WorkoutResponse struct {
	ID             int32                    `json:"id"`
	Title          string                   `json:"title"`
	Description    string                   `json:"description"`
	Difficulty     string                   `json:"difficulty"`
	Category       string                   `json:"category"`
	DurationMin    int32                    `json:"duration_min"`
	CaloriesBurned int32                    `json:"calories_burned"`
	CreatedBy      int32                    `json:"created_by"`
	CreatedFor     int32                    `json:"created_for,omitempty"`
	LikeCount      int32                    `json:"like_count"`
	DislikeCount   int32                    `json:"dislike_count"`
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

type UpdateWorkoutImageRequest struct {
	ImageURL string `json:"image_url" binding:"required,url,max=2048,min=10"`
}

func (server *Server) createWorkout(ctx *gin.Context) {
	var req CreateWorkoutRequest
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
		haveConnection, err := server.store.CheckActiveConnection(ctx, db.CheckActiveConnectionParams{
			User1:          userID,
			User2:          *req.CreatedFor,
			ConnectionType: db.ConnectionTypeTRAINERCLIENT,
		})
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		if !haveConnection {
			ctx.JSON(http.StatusForbidden, gin.H{"error": "you are not connected to this user"})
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

	imageURL := req.ImageUrl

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
	rsp := WorkoutResponse{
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
		CreatedAt:      workout.CreatedAt.Time,
	}

	ctx.JSON(http.StatusCreated, rsp)
}

func (server *Server) UpdateWorkoutImage(ctx *gin.Context) {
	var uri struct {
		ID int32 `uri:"id" binding:"required,min=1"`
	}
	if err := ctx.ShouldBindUri(&uri); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	var req UpdateWorkoutImageRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	workout, err := server.store.GetWorkoutDetail(ctx, db.GetWorkoutDetailParams{
		WorkoutID: uri.ID,
		UserID:    sql.NullInt32{Int32: payload.User.ID, Valid: true},
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "workout not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if workout.CreatedBy != payload.User.ID {
		ctx.JSON(http.StatusForbidden, gin.H{
			"error": "only the workout creator can update its image",
		})
		return
	}

	updated, err := server.store.UpdateWorkoutImage(ctx, db.UpdateWorkoutImageParams{
		ID:       uri.ID,
		ImageUrl: req.ImageURL,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "workout not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, gin.H{
		"success": true,
		"message": "Workout image updated successfully.",
		"data": gin.H{
			"id":        updated.ID,
			"image_url": updated.ImageUrl,
		},
	})
}

type deleteWorkoutExerciseRequest struct {
	WorkoutID         int32 `uri:"id" binding:"required,min=1"`
	WorkoutExerciseID int32 `uri:"exercise_id" binding:"required,min=1"`
}

type deleteWorkoutRequest struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

func (server *Server) DeleteWorkout(ctx *gin.Context) {
	var req deleteWorkoutRequest
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	workout, err := server.store.GetWorkoutDetail(ctx, db.GetWorkoutDetailParams{
		WorkoutID: req.ID,
		UserID:    sql.NullInt32{Int32: payload.User.ID, Valid: true},
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "workout not found or you do not have permission to delete it"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	if workout.CreatedBy != payload.User.ID {
		ctx.JSON(http.StatusNotFound, gin.H{"error": "workout not found or you do not have permission to delete it"})
		return
	}

	impactedPlans, err := server.store.ListCurrentAIPlansReferencingWorkout(ctx, sql.NullInt32{Int32: req.ID, Valid: true})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	deleted, err := server.store.DeleteWorkout(ctx, db.DeleteWorkoutParams{
		ID:     req.ID,
		UserID: payload.User.ID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "workout not found or you do not have permission to delete it"})
			return
		}
		var pgErr *pq.Error
		if errors.As(err, &pgErr) && string(pgErr.Code) == "23503" {
			ctx.JSON(http.StatusConflict, gin.H{
				"error": "This workout is still referenced by another plan or record and cannot be deleted.",
			})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	actor := payload.User.ToDBUser()
	for _, impactedPlan := range impactedPlans {
		server.notifyAIPlanWorkoutRemoved(ctx, impactedPlan.UserID, impactedPlan.PlanID, workout.Title, &actor)
	}

	ctx.JSON(http.StatusOK, gin.H{
		"success":    true,
		"message":    "Workout deleted successfully.",
		"workout_id": deleted.ID,
	})
}

func (server *Server) DeleteWorkoutExercise(ctx *gin.Context) {
	var req deleteWorkoutExerciseRequest
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	workout, err := server.store.GetWorkoutDetail(ctx, db.GetWorkoutDetailParams{
		WorkoutID: req.WorkoutID,
		UserID:    sql.NullInt32{Int32: payload.User.ID, Valid: true},
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "workout not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	if workout.CreatedBy != payload.User.ID {
		ctx.JSON(http.StatusForbidden, gin.H{"error": "only the workout creator can remove exercises"})
		return
	}

	count, err := server.store.CountWorkoutExercises(ctx, req.WorkoutID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	if count <= 1 {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "Workout must keep at least one exercise."})
		return
	}

	deleted, err := server.store.DeleteWorkoutExercise(ctx, db.DeleteWorkoutExerciseParams{
		WorkoutID:         req.WorkoutID,
		WorkoutExerciseID: req.WorkoutExerciseID,
		UserID:            payload.User.ID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "workout exercise not found or you do not have permission to delete it"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, gin.H{
		"success":             true,
		"message":             "Exercise removed from workout.",
		"workout_id":          deleted.WorkoutID,
		"workout_exercise_id": deleted.ID,
	})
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
	isPublicQuery := req.IsPublished != nil && *req.IsPublished
	var diffFilter, catFilter string
	var diffDB db.NullDifficultyLevel
	var catDB db.NullWorkoutCategory
	var minC, maxC int32
	var minCDB, maxCDB sql.NullInt32

	if req.Difficulty != nil {
		diffFilter = *req.Difficulty
		diffDB = db.NullDifficultyLevel{DifficultyLevel: db.DifficultyLevel(*req.Difficulty), Valid: true}
	}
	if req.Category != nil {
		catFilter = *req.Category
		catDB = db.NullWorkoutCategory{WorkoutCategory: db.WorkoutCategory(*req.Category), Valid: true}
	}
	if req.MinCalories != nil {
		minC = *req.MinCalories
		minCDB = sql.NullInt32{Int32: *req.MinCalories, Valid: true}
	}
	if req.MaxCalories != nil {
		maxC = *req.MaxCalories
		maxCDB = sql.NullInt32{Int32: *req.MaxCalories, Valid: true}
	}

	var workoutsDB []db.Workout
	if isPublicQuery {
		// Build robust cache key containing ALL filters to prevent collisions
		cacheKey := fmt.Sprintf("workouts:public:page:%d:size:%d:sort:%s:diff:%s:cat:%s:minC:%d:maxC:%d",
			req.PageNumber, req.PageSize, sortBy, diffFilter, catFilter, minC, maxC)

		// Attempt Redis Cache Hit
		cachedData, err := server.Cloud.redis.Get(ctx, cacheKey).Result()
		if err == nil {
			var cachedWorkouts []WorkoutResponse
			if json.Unmarshal([]byte(cachedData), &cachedWorkouts) == nil {
				ctx.JSON(http.StatusOK, cachedWorkouts)
				return
			}
		}

		arg := db.ListPublicWorkoutsParams{
			SortBy:      sortBy,
			Limit:       req.PageSize,
			Offset:      (req.PageNumber - 1) * req.PageSize,
			Difficulty:  diffDB,
			Category:    catDB,
			MinCalories: minCDB,
			MaxCalories: maxCDB,
		}

		dbRes, err := server.store.ListPublicWorkouts(ctx, arg)
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}

		// Map response to shared slice
		for _, w := range dbRes {
			workoutsDB = append(workoutsDB, db.Workout{
				ID:             w.ID,
				Title:          w.Title,
				Description:    w.Description,
				Difficulty:     w.Difficulty,
				Category:       w.Category,
				DurationMin:    w.DurationMin,
				CaloriesBurned: w.CaloriesBurned,
				CreatedBy:      w.CreatedBy,
				CreatedFor:     w.CreatedFor,
				Published:      w.Published,
				ImageUrl:       w.ImageUrl,
				LikeCount:      w.LikeCount,
				DislikeCount:   w.DislikeCount,
				CreatedAt:      w.CreatedAt,
			})
		}
		// ROUTE 2: MY PRIVATE FEED
	} else {
		var targetUserDB sql.NullInt32
		if req.TargetUser != nil {
			if payload.User.Role != db.UserRoleTRAINER {
				ctx.JSON(http.StatusForbidden, gin.H{"error": "only trainers can view specific client workouts"})
				return
			}
			targetUserDB = sql.NullInt32{Int32: *req.TargetUser, Valid: true}
		}

		arg := db.ListMyWorkoutsParams{
			UserID:      sql.NullInt32{Int32: payload.User.ID, Valid: true},
			SortBy:      sortBy,
			Limit:       req.PageSize,
			Offset:      (req.PageNumber - 1) * req.PageSize,
			Difficulty:  diffDB,
			Category:    catDB,
			MinCalories: minCDB,
			MaxCalories: maxCDB,
			TargetUser:  targetUserDB,
		}

		dbRes, err := server.store.ListMyWorkouts(ctx, arg)
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}

		for _, w := range dbRes {
			workoutsDB = append(workoutsDB, db.Workout{
				ID:             w.ID,
				Title:          w.Title,
				Description:    w.Description,
				Difficulty:     w.Difficulty,
				Category:       w.Category,
				DurationMin:    w.DurationMin,
				CaloriesBurned: w.CaloriesBurned,
				CreatedBy:      w.CreatedBy,
				CreatedFor:     w.CreatedFor,
				Published:      w.Published,
				ImageUrl:       w.ImageUrl,
				LikeCount:      w.LikeCount,
				DislikeCount:   w.DislikeCount,
				CreatedAt:      w.CreatedAt,
			})
		}
	}

	// MAP TO JSON RESPONSE & SAVE TO CACHE
	var resp []WorkoutResponse
	for _, w := range workoutsDB {
		resp = append(resp, WorkoutResponse{
			ID:             w.ID,
			Title:          w.Title,
			Description:    w.Description,
			Difficulty:     string(w.Difficulty),
			Category:       string(w.Category),
			DurationMin:    w.DurationMin,
			CaloriesBurned: w.CaloriesBurned,
			CreatedBy:      w.CreatedBy,
			CreatedFor:     w.CreatedFor.Int32, // Note: Handled as 0 if invalid depending on your struct
			Published:      w.Published,
			ImageUrl:       w.ImageUrl,
			LikeCount:      w.LikeCount,
			DislikeCount:   w.DislikeCount,
			CreatedAt:      w.CreatedAt.Time,
		})
	}

	if resp == nil {
		resp = []WorkoutResponse{}
	}

	// Save to Redis ONLY if it was a public query
	if isPublicQuery {
		cacheKey := fmt.Sprintf("workouts:public:page:%d:size:%d:sort:%s:diff:%s:cat:%s:minC:%d:maxC:%d",
			req.PageNumber, req.PageSize, sortBy, diffFilter, catFilter, minC, maxC)

		jsonBytes, _ := json.Marshal(resp)
		server.Cloud.redis.Set(ctx, cacheKey, jsonBytes, 10*time.Minute)
	}

	ctx.JSON(http.StatusOK, resp)
}

type WorkoutExerciseDetailResponse struct {
	WorkoutExerciseID int32   `json:"workout_exercise_id"`
	ExerciseID        string  `json:"exercise_id"`
	Name              string  `json:"name"`
	Equipment         *string `json:"equipment"`
	OrderNo           int32   `json:"order_no"`
	Sets              int32   `json:"sets"`
	Reps              int32   `json:"reps"`
	MinReps           int32   `json:"min_reps"`
	MaxReps           int32   `json:"max_reps"`
	RestSeconds       int32   `json:"rest_seconds"`
	Tempo             *string `json:"tempo"`
	Unilateral        bool    `json:"unilateral"`
	FirstImageUrl     *string `json:"first_image_url"`
}

func interfaceRawJSON(value interface{}) json.RawMessage {
	switch v := value.(type) {
	case nil:
		return nil
	case json.RawMessage:
		return v
	case []byte:
		return json.RawMessage(v)
	case string:
		return json.RawMessage(v)
	case pqtype.NullRawMessage:
		if v.Valid {
			return v.RawMessage
		}
		return nil
	default:
		return nil
	}
}

type WorkoutDetailResponse struct {
	ID              int32                           `json:"id"`
	Title           string                          `json:"title"`
	Description     string                          `json:"description"`
	Difficulty      db.DifficultyLevel              `json:"difficulty"`
	Category        db.WorkoutCategory              `json:"category"`
	DurationMin     int32                           `json:"duration_min"`
	CaloriesBurned  int32                           `json:"calories_burned"`
	CreatedBy       int32                           `json:"created_by"`
	CreatedFor      *int32                          `json:"created_for,omitempty"`
	Published       bool                            `json:"published"`
	ImageUrl        string                          `json:"image_url"`
	LikeCount       int32                           `json:"like_count"`
	DislikeCount    int32                           `json:"dislike_count"`
	CreatedAt       time.Time                       `json:"created_at"`
	AiPlanLinkCount int32                           `json:"ai_plan_link_count"`
	Exercises       []WorkoutExerciseDetailResponse `json:"exercises"`
}

func (server *Server) getWorkoutDetail(ctx *gin.Context) {
	var req struct {
		ID int32 `uri:"id" binding:"required,min=1"`
	}

	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	workout, err := server.store.GetWorkoutDetail(ctx, db.GetWorkoutDetailParams{
		WorkoutID: req.ID,
		UserID:    sql.NullInt32{Int32: payload.User.ID, Valid: true},
	})

	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "workout not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	// 2. Unmarshal the exercises JSON array
	var parsedExercises []WorkoutExerciseDetailResponse

	exerciseBytes := interfaceRawJSON(workout.Exercises)
	if len(exerciseBytes) > 0 && string(exerciseBytes) != "null" {
		if err := json.Unmarshal(exerciseBytes, &parsedExercises); err != nil {
			ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to parse exercises"})
			return
		}
	}
	resp := WorkoutDetailResponse{
		ID:              workout.ID,
		Title:           workout.Title,
		Description:     workout.Description,
		Difficulty:      workout.Difficulty,
		Category:        workout.Category,
		DurationMin:     workout.DurationMin,
		CaloriesBurned:  workout.CaloriesBurned,
		CreatedBy:       workout.CreatedBy,
		Published:       workout.Published,
		ImageUrl:        workout.ImageUrl,
		LikeCount:       workout.LikeCount,
		DislikeCount:    workout.DislikeCount,
		CreatedAt:       workout.CreatedAt.Time,
		AiPlanLinkCount: workout.AiPlanLinkCount,
		Exercises:       parsedExercises,
	}

	if workout.CreatedFor.Valid {
		resp.CreatedFor = &workout.CreatedFor.Int32
	}

	ctx.JSON(http.StatusOK, resp)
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
	activeSession, err := server.store.GetActiveSession(ctx, payload.User.ID)
	if err == nil && activeSession.SessionID > 0 {
		ctx.JSON(http.StatusConflict, gin.H{
			"error":             "You already have an active workout session.",
			"active_session_id": activeSession.SessionID,
		})
		return
	} else if err != nil && err != sql.ErrNoRows {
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

func (server *Server) GetActiveSession(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	activeSession, err := server.store.GetActiveSession(ctx, payload.User.ID)
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusOK, gin.H{
				"has_active_session": false,
			})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	nextStep, err := server.store.GetNextSessionStep(ctx, activeSession.SessionID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			_, updateErr := server.store.CompleteWorkoutSession(ctx,
				db.CompleteWorkoutSessionParams{SessionID: activeSession.SessionID, UserID: payload.User.ID})
			if updateErr != nil {
				ctx.JSON(http.StatusInternalServerError, errorResponse(updateErr))
				return
			}
			ctx.JSON(http.StatusOK, gin.H{
				"has_active_session": true,
				"session": gin.H{
					"session_id":    activeSession.SessionID,
					"workout_id":    activeSession.WorkoutID.Int32,
					"workout_title": activeSession.WorkoutTitleSnapshot,
					"start_time":    activeSession.StartTime.Time,
				},
				"is_finished": true,
				"next_step":   nil,
			})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, gin.H{
		"has_active_session": true,
		"session": gin.H{
			"session_id":    activeSession.SessionID,
			"workout_id":    activeSession.WorkoutID.Int32,
			"workout_title": activeSession.WorkoutTitleSnapshot,
			"start_time":    activeSession.StartTime.Time,
		},
		"is_finished": false,
		"next_step":   sessionStepPayload(nextStep),
	})
}

func sessionStepPayload(nextStep db.GetNextSessionStepRow) gin.H {
	return gin.H{
		"blueprint_id":   nextStep.BlueprintID,
		"exercise_name":  nextStep.ExerciseNameSnapshot,
		"min_reps":       nextStep.MinReps,
		"max_reps":       nextStep.MaxReps,
		"rest_seconds":   nextStep.RestSeconds,
		"tempo":          nextStep.Tempo.String,
		"order_no":       nextStep.OrderNo,
		"target_sets":    nextStep.TargetSets,
		"completed_sets": nextStep.CompletedSets,
	}
}

type logSetRequest struct {
	SessionID        int32   `json:"session_id" binding:"required,min=1"`
	WeightKg         float64 `json:"weight_kg" binding:"min=0"`
	RepsCompleted    int32   `json:"reps_completed" binding:"required,min=0"`
	TimeTakenSeconds int32   `json:"time_taken_seconds" binding:"required,min=1"`
}

func (server *Server) LogWorkoutSet(ctx *gin.Context) {
	var req logSetRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	nextStep, err := server.store.GetNextSessionStep(ctx, req.SessionID)
	if err != nil {
		if err == sql.ErrNoRows {
			_, updateErr := server.store.CompleteWorkoutSession(ctx,
				db.CompleteWorkoutSessionParams{SessionID: req.SessionID, UserID: payload.User.ID})
			if updateErr != nil {
				ctx.JSON(http.StatusInternalServerError, errorResponse(updateErr))
				return
			}
			ctx.JSON(http.StatusOK, gin.H{
				"message":     "workout is finished",
				"is_finished": true,
				"next_step":   nil,
			})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	loggedSet, err := server.store.LogWorkoutSet(ctx, db.LogWorkoutSetParams{
		BlueprintID:      nextStep.BlueprintID,
		WeightKg:         req.WeightKg,
		RepsCompleted:    req.RepsCompleted,
		TimeTakenSeconds: req.TimeTakenSeconds,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	updatedNextStep, err := server.store.GetNextSessionStep(ctx, req.SessionID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			_, updateErr := server.store.CompleteWorkoutSession(ctx,
				db.CompleteWorkoutSessionParams{SessionID: req.SessionID, UserID: payload.User.ID})
			if updateErr != nil {
				ctx.JSON(http.StatusInternalServerError, errorResponse(updateErr))
				return
			}
			ctx.JSON(http.StatusOK, gin.H{
				"logged_set":  loggedSet,
				"message":     "workout is finished",
				"is_finished": true,
				"next_step":   nil,
			})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, gin.H{
		"logged_set":  loggedSet,
		"is_finished": false,
		"next_step":   sessionStepPayload(updatedNextStep),
	})
}

type getSessionSummaryRequest struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}
type sessionSummaryResponse struct {
	SessionID           int32     `json:"session_id"`
	WorkoutTitle        string    `json:"workout_title"`
	StartTime           time.Time `json:"start_time"`
	EndTime             time.Time `json:"end_time"`
	DurationMinutes     int32     `json:"duration_minutes"`
	DurationSeconds     int32     `json:"duration_seconds"`
	TotalCaloriesBurned float64   `json:"total_calories_burned"`
	TotalVolumeKg       float64   `json:"total_volume_kg"`
	TotalSetsCompleted  int32     `json:"total_sets_completed"`
}

func (server *Server) GetSessionSummary(ctx *gin.Context) {
	var req getSessionSummaryRequest
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	summary, err := server.store.GetSessionSummary(ctx, db.GetSessionSummaryParams{
		SessionID: req.ID,
		UserID:    payload.User.ID,
	})
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "session not found or unauthorized"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if !summary.EndTime.Valid {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "This workout session is still in progress."})
		return
	}

	rsp := sessionSummaryResponse{
		SessionID:           summary.SessionID,
		WorkoutTitle:        summary.WorkoutTitleSnapshot,
		StartTime:           summary.StartTime.Time,
		EndTime:             summary.EndTime.Time,
		DurationMinutes:     summary.DurationMinutes,
		DurationSeconds:     summary.DurationSeconds,
		TotalCaloriesBurned: summary.TotalCaloriesBurned.Float64,
		TotalVolumeKg:       summary.TotalVolumeKg,
		TotalSetsCompleted:  summary.TotalSetsCompleted,
	}

	ctx.JSON(http.StatusOK, gin.H{
		"success": true,
		"data":    rsp,
	})
}

type finishSessionRequest struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

func (server *Server) FinishWorkoutSession(ctx *gin.Context) {
	var req finishSessionRequest
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	session, err := server.store.CompleteWorkoutSession(ctx, db.CompleteWorkoutSessionParams{
		SessionID: req.ID,
		UserID:    payload.User.ID,
	})
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusBadRequest, gin.H{"error": "Session not found, unauthorized, or already completed."})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, gin.H{
		"success": true,
		"message": "Workout completed successfully",
		"session": session,
	})
}

type WorkoutHistoryResponse struct {
	ID                  int32              `json:"id"`
	WorkoutID           *int32             `json:"workout_id,omitempty"`
	Title               string             `json:"title"`
	Category            db.WorkoutCategory `json:"category"`
	StartTime           time.Time          `json:"start_time"`
	EndTime             time.Time          `json:"end_time"`
	TotalCaloriesBurned float64            `json:"total_calories_burned"`
	Notes               string             `json:"notes"`
	ExerciseCount       int64              `json:"exercise_count"`
}

func (server *Server) GetWorkoutHistory(ctx *gin.Context) {
	var resp []WorkoutHistoryResponse
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}
	workoutHistory, err := server.store.GetWorkoutHistory(ctx, payload.User.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "workout history not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	for _, workout := range workoutHistory {
		var workoutID *int32
		if workout.WorkoutID.Valid {
			workoutID = &workout.WorkoutID.Int32
		}
		resp = append(resp, WorkoutHistoryResponse{
			ID:                  workout.ID,
			WorkoutID:           workoutID,
			Title:               workout.Title,
			Category:            workout.Category.WorkoutCategory,
			StartTime:           workout.StartTime.Time,
			EndTime:             workout.EndTime.Time,
			TotalCaloriesBurned: workout.TotalCaloriesBurned.Float64,
			Notes:               workout.Notes.String,
			ExerciseCount:       workout.ExerciseCount,
		})
	}
	ctx.JSON(http.StatusOK, resp)

}

type WorkoutSetResponse struct {
	SetNumber     int32   `json:"set_number"`
	WeightKg      float64 `json:"weight_kg"`
	RepsCompleted int32   `json:"reps_completed"`
}

type ExerciseBlueprintResponse struct {
	ExerciseName string               `json:"exercise_name_snapshot"`
	Sets         []WorkoutSetResponse `json:"sets"`
}

type DetailedWorkoutHistoryResponse struct {
	ID        int32                       `json:"id"`
	Title     string                      `json:"workout_title_snapshot"`
	StartTime time.Time                   `json:"start_time"`
	EndTime   time.Time                   `json:"end_time"`
	Exercises []ExerciseBlueprintResponse `json:"exercises"`
}

func (server *Server) GetWorkoutHistoryDetail(ctx *gin.Context) {
	var req struct {
		ID int32 `uri:"id" binding:"required,min=1"`
	}
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	workoutDetailDB, err := server.store.GetWorkoutHistoryDetail(ctx, db.GetWorkoutHistoryDetailParams{
		WorkoutID: req.ID,
		UserID:    payload.User.ID,
	})

	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "workout session not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	var parsedExercises []ExerciseBlueprintResponse
	if len(workoutDetailDB.Exercises) > 0 && string(workoutDetailDB.Exercises) != "null" {
		// Unmarshal the raw bytes into our Go slice
		if err := json.Unmarshal(workoutDetailDB.Exercises, &parsedExercises); err != nil {
			ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to parse workout exercises data"})
			return
		}
	}
	var performedExercises []ExerciseBlueprintResponse
	for i := range parsedExercises {
		if len(parsedExercises[i].Sets) > 0 {
			performedExercises = append(performedExercises, parsedExercises[i])
		}
	}
	if performedExercises == nil {
		performedExercises = []ExerciseBlueprintResponse{}
	}

	resp := DetailedWorkoutHistoryResponse{
		ID:        workoutDetailDB.ID,
		Title:     workoutDetailDB.WorkoutTitleSnapshot,
		StartTime: workoutDetailDB.StartTime.Time,
		EndTime:   workoutDetailDB.EndTime.Time,
		Exercises: performedExercises,
	}
	ctx.JSON(http.StatusOK, resp)
}
