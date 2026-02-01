package api

import (
	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/util"
	"net/http"
)

type FindNearbyUsersRequest struct {
	RadiusMeters float64      `json:"radius_meters" binding:"required,min=100,max=500000"`
	Role         *db.UserRole `json:"role"`
	Page         int32        `json:"page"`
	PageSize     int32        `json:"page_size"`
}

type NearbyUserResponse struct {
	ID             int32         `json:"id"`
	FirstName      string        `json:"first_name"`
	LastName       string        `json:"last_name"`
	Email          string        `json:"email"`
	Gender         string        `json:"gender"`
	Role           db.UserRole   `json:"role"`
	Goals          []db.UserGoal `json:"goals"`
	DistanceMeters *float64      `json:"distance_meters"`
	DistanceKm     *float64      `json:"distance_km"`
}

func (server *Server) FindNearbyUsers(ctx *gin.Context) {
	var req FindNearbyUsersRequest
	userPayload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	userID := userPayload.User.ID
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	if req.Role != nil && !util.IsValidUserRole(req.Role) {
		ctx.JSON(http.StatusBadRequest, gin.H{
			"error":       "Invalid role",
			"valid_roles": []string{"USER", "ADMIN", "TRAINER", "NUTRITIONIST"},
		})
		return
	}

	if req.Page == 0 {
		req.Page = 1
	}
	if req.PageSize == 0 {
		req.PageSize = 20
	}

	offset := (req.Page - 1) * req.PageSize
	userLocation, err := server.store.GetUserLocation(ctx, userID)

	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{
			"error": "Cant get user location",
		})
		return
	}
	if !userLocation.Latitude.Valid || !userLocation.Longitude.Valid {
		ctx.JSON(http.StatusBadRequest, gin.H{
			"error": "You need to set your location first before searching for nearby users",
		})
		return
	}
	latitude := userLocation.Latitude.Float64
	longitude := userLocation.Longitude.Float64

	var role db.NullUserRole
	if req.Role != nil {
		role = db.NullUserRole{
			UserRole: *req.Role,
			Valid:    true,
		}
	} else {
		role = db.NullUserRole{
			Valid: false,
		}
	}

	users, err := server.store.FindNearbyUsers(ctx, db.FindNearbyUsersParams{
		Latitude:      latitude,
		Longitude:     longitude,
		RadiusMeters:  req.RadiusMeters,
		Role:          role,
		ExcludeUserID: userID,
		LimitCount:    req.PageSize,
		OffsetCount:   offset,
	})

	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Cannot find nearby users", "details": err.Error()})
		return
	}

	total, err := server.store.CountNearbyUsers(ctx, db.CountNearbyUsersParams{
		Latitude:      latitude,
		Longitude:     longitude,
		RadiusMeters:  req.RadiusMeters,
		Role:          role,
		ExcludeUserID: userID,
	})

	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Cannot count nearby users"})
		return
	}

	nearbyUsers := make([]NearbyUserResponse, len(users))
	for i, user := range users {
		res := NearbyUserResponse{
			ID:        user.ID,
			FirstName: user.FirstName,
			LastName:  user.LastName,
			Email:     user.Email,
			Gender:    user.Gender,
			Role:      user.Role,
			Goals:     user.Goals,
		}
		if user.DistanceMeters.Valid {
			m := user.DistanceMeters.Float64
			km := m / 1000
			res.DistanceMeters = &m
			res.DistanceKm = &km
		}

		nearbyUsers[i] = res
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Nearby users found",
		Data: map[string]interface{}{
			"users":       nearbyUsers,
			"total":       total,
			"page":        req.Page,
			"page_size":   req.PageSize,
			"total_pages": (total + int64(req.PageSize) - 1) / int64(req.PageSize),
		},
	})
}
