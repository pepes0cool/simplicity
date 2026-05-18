package api

import (
	"database/sql"
	"errors"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type publicProfileResponse struct {
	UserID           int32                   `json:"user_id"`
	IsPrivate        bool                    `json:"is_private"`
	FirstName        string                  `json:"first_name"`
	LastName         string                  `json:"last_name"`
	DisplayName      string                  `json:"display_name"`
	AvatarURL        string                  `json:"avatar_url"`
	Role             string                  `json:"role,omitempty"`
	Goals            []db.UserGoal           `json:"goals,omitempty"`
	ConnectionStatus string                  `json:"connection_status"`
	ConnectionType   string                  `json:"connection_type,omitempty"`
	Forum            publicProfileForum      `json:"forum,omitempty"`
	WorkoutStats     *publicProfileWorkout   `json:"workout_stats,omitempty"`
	Nutrition        *publicProfileNutrition `json:"nutrition,omitempty"`
}

type publicProfileForum struct {
	PostCount       int32  `json:"post_count"`
	CommentCount    int32  `json:"comment_count"`
	LatestPostTitle string `json:"latest_post_title,omitempty"`
	LatestPostAt    string `json:"latest_post_at,omitempty"`
}

type publicProfileWorkout struct {
	TotalSessions       int32   `json:"total_sessions"`
	LastWorkoutAt       string  `json:"last_workout_at,omitempty"`
	TotalCaloriesBurned float64 `json:"total_calories_burned"`
}

type publicProfileNutrition struct {
	LatestMealPlanTitle string  `json:"latest_meal_plan_title,omitempty"`
	LatestMealPlanAt    string  `json:"latest_meal_plan_at,omitempty"`
	LoggedDays          int32   `json:"logged_days"`
	AverageCalories     float64 `json:"average_calories"`
}

func (server *Server) GetPublicUserProfile(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	profileUserID, err := strconv.ParseInt(ctx.Param("id"), 10, 32)
	if err != nil || profileUserID <= 0 {
		ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("invalid user id")))
		return
	}

	row, err := server.store.GetPublicUserProfile(ctx, db.GetPublicUserProfileParams{
		ViewerID:      payload.User.ID,
		ProfileUserID: int32(profileUserID),
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "USER_NOT_FOUND", "User was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	profile := mapPublicProfileResponse(row)
	if !row.PublicProfile && payload.User.ID != row.ID {
		profile.IsPrivate = true
		profile.Role = ""
		profile.Goals = nil
		profile.Forum = publicProfileForum{}
		profile.WorkoutStats = nil
		profile.Nutrition = nil
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"profile": profile,
		},
	})
}

func mapPublicProfileResponse(row db.GetPublicUserProfileRow) publicProfileResponse {
	avatarURL := ""
	if row.ProfilePictureUrl.Valid {
		avatarURL = row.ProfilePictureUrl.String
	}

	connectionType := ""
	if row.ConnectionType.Valid {
		connectionType = row.ConnectionType.String
	}

	profile := publicProfileResponse{
		UserID:           row.ID,
		IsPrivate:        false,
		FirstName:        row.FirstName,
		LastName:         row.LastName,
		DisplayName:      strings.TrimSpace(row.FirstName + " " + row.LastName),
		AvatarURL:        avatarURL,
		Role:             string(row.Role),
		Goals:            row.Goals,
		ConnectionStatus: row.ConnectionStatus,
		ConnectionType:   connectionType,
		Forum: publicProfileForum{
			PostCount:       row.ForumPostCount,
			CommentCount:    row.ForumCommentCount,
			LatestPostTitle: row.LatestPostTitle,
			LatestPostAt:    formatNullTime(row.LatestPostAt),
		},
	}

	if row.ShowWorkoutStats {
		lastWorkoutAt := ""
		if row.WorkoutTotalSessions > 0 && row.LastWorkoutAt.Year() > 1970 {
			lastWorkoutAt = row.LastWorkoutAt.Format(time.RFC3339)
		}
		profile.WorkoutStats = &publicProfileWorkout{
			TotalSessions:       row.WorkoutTotalSessions,
			LastWorkoutAt:       lastWorkoutAt,
			TotalCaloriesBurned: row.WorkoutTotalCaloriesBurned,
		}
	}

	if row.ShowNutritionStats {
		profile.Nutrition = &publicProfileNutrition{
			LatestMealPlanTitle: row.LatestMealPlanTitle,
			LatestMealPlanAt:    formatNullTime(row.LatestMealPlanAt),
			LoggedDays:          row.NutritionLoggedDays,
			AverageCalories:     row.NutritionAvgCalories,
		}
	}

	return profile
}
