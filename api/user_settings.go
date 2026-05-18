package api

import (
	"database/sql"
	"net/http"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type userSettingsResponse struct {
	UserID                          int32  `json:"user_id"`
	Language                        string `json:"language"`
	Theme                           string `json:"theme"`
	UnitSystem                      string `json:"unit_system"`
	PushNotificationsEnabled        bool   `json:"push_notifications_enabled"`
	NearbyDiscoverable              bool   `json:"nearby_discoverable"`
	PublicProfile                   bool   `json:"public_profile"`
	ShowWorkoutStats                bool   `json:"show_workout_stats"`
	ShowNutritionStats              bool   `json:"show_nutrition_stats"`
	WorkoutSessionsPerWeek          int32  `json:"workout_sessions_per_week"`
	PreferredWorkoutDurationMinutes int32  `json:"preferred_workout_duration_minutes"`
}

type updateUserSettingsRequest struct {
	Language                        string `json:"language" binding:"required,oneof=en vi"`
	Theme                           string `json:"theme" binding:"required,oneof=system dark light"`
	UnitSystem                      string `json:"unit_system" binding:"required,oneof=metric imperial"`
	PushNotificationsEnabled        bool   `json:"push_notifications_enabled"`
	NearbyDiscoverable              bool   `json:"nearby_discoverable"`
	PublicProfile                   bool   `json:"public_profile"`
	ShowWorkoutStats                bool   `json:"show_workout_stats"`
	ShowNutritionStats              bool   `json:"show_nutrition_stats"`
	WorkoutSessionsPerWeek          int32  `json:"workout_sessions_per_week" binding:"required,min=1,max=14"`
	PreferredWorkoutDurationMinutes int32  `json:"preferred_workout_duration_minutes" binding:"required,min=10,max=180"`
}

func mapUserSettingsResponse(settings db.UserSetting) userSettingsResponse {
	return userSettingsResponse{
		UserID:                          settings.UserID,
		Language:                        settings.Language,
		Theme:                           settings.Theme,
		UnitSystem:                      settings.UnitSystem,
		PushNotificationsEnabled:        settings.PushNotificationsEnabled,
		NearbyDiscoverable:              settings.NearbyDiscoverable,
		PublicProfile:                   settings.PublicProfile,
		ShowWorkoutStats:                settings.ShowWorkoutStats,
		ShowNutritionStats:              settings.ShowNutritionStats,
		WorkoutSessionsPerWeek:          settings.WorkoutSessionsPerWeek,
		PreferredWorkoutDurationMinutes: settings.PreferredWorkoutDurationMinutes,
	}
}

func (server *Server) GetUserSettings(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	settings, err := server.store.GetUserSettings(ctx, payload.User.ID)
	if err != nil {
		if err == sql.ErrNoRows {
			settings, err = server.store.CreateDefaultUserSettings(ctx, payload.User.ID)
		}
		if err != nil {
			writeCatalogError(ctx, http.StatusInternalServerError, "USER_SETTINGS_FETCH_FAILED", "Unable to load settings right now.", withRetryable(true))
			return
		}
	}

	ctx.JSON(http.StatusOK, gin.H{
		"success": true,
		"data": gin.H{
			"settings": mapUserSettingsResponse(settings),
		},
	})
}

func (server *Server) UpdateUserSettings(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	var req updateUserSettingsRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	settings, err := server.store.UpsertUserSettings(ctx, db.UpsertUserSettingsParams{
		UserID:                          payload.User.ID,
		Language:                        req.Language,
		Theme:                           req.Theme,
		UnitSystem:                      req.UnitSystem,
		PushNotificationsEnabled:        req.PushNotificationsEnabled,
		NearbyDiscoverable:              req.NearbyDiscoverable,
		PublicProfile:                   req.PublicProfile,
		ShowWorkoutStats:                req.ShowWorkoutStats,
		ShowNutritionStats:              req.ShowNutritionStats,
		WorkoutSessionsPerWeek:          req.WorkoutSessionsPerWeek,
		PreferredWorkoutDurationMinutes: req.PreferredWorkoutDurationMinutes,
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "USER_SETTINGS_UPDATE_FAILED", "Unable to update settings right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, gin.H{
		"success": true,
		"data": gin.H{
			"settings": mapUserSettingsResponse(settings),
		},
	})
}
