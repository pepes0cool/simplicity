package api

import (
	"database/sql"
	"net/http"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/util"
)

type FindNearbyUsersRequest struct {
	RadiusMeters float64 `form:"radius_meters" binding:"required,min=100,max=500000"`
	Role         string  `form:"role" binding:"omitempty,oneof=TRAINER NUTRITIONIST USER"`
	Page         int32   `form:"page" binding:"omitempty,min=1"`
	PageSize     int32   `form:"page_size" binding:"omitempty,min=1,max=100"`
}

type NearbyUserResponse struct {
	ID                                 int32              `json:"id"`
	FirstName                          string             `json:"first_name"`
	LastName                           string             `json:"last_name"`
	ProfilePictureURL                  *string            `json:"profile_picture_url"`
	Email                              string             `json:"email"`
	Gender                             string             `json:"gender"`
	Role                               db.UserRole        `json:"role"`
	Goals                              []db.UserGoal      `json:"goals"`
	DistanceMeters                     *float64           `json:"distance_meters"`
	DistanceKm                         *float64           `json:"distance_km"`
	ConnectionStatus                   string             `json:"connection_status"`
	ConnectionType                     *db.ConnectionType `json:"connection_type,omitempty"`
	CanSendConnectionRequest           bool               `json:"can_send_connection_request"`
	ConnectionRequestRetryAfterAt      *string            `json:"connection_request_retry_after_at,omitempty"`
	ConnectionRequestRetryAfterSeconds *int64             `json:"connection_request_retry_after_seconds,omitempty"`
}

func (server *Server) FindNearbyUsers(ctx *gin.Context) {
	var req FindNearbyUsersRequest
	userPayload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}
	userID := userPayload.User.ID
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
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
		if err == sql.ErrNoRows {
			writeCatalogError(ctx, http.StatusBadRequest, "NEARBY_LOCATION_REQUIRED", "You need to set your location before searching nearby users.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "NEARBY_SEARCH_FAILED", "Unable to search nearby users right now.", withRetryable(true))
		return
	}
	latitude, hasLatitude := nullableInterfaceFloat64(userLocation.Latitude)
	longitude, hasLongitude := nullableInterfaceFloat64(userLocation.Longitude)
	if !hasLatitude || !hasLongitude {
		writeCatalogError(ctx, http.StatusBadRequest, "NEARBY_LOCATION_REQUIRED", "You need to set your location before searching nearby users.")
		return
	}

	var role db.NullUserRole
	if req.Role != "" {
		parsedRole := db.UserRole(req.Role)
		if !util.IsValidUserRole(&parsedRole) {
			writeCatalogError(ctx, http.StatusBadRequest, "NEARBY_INVALID_ROLE", "Selected role filter is invalid.", withField("role"))
			return
		}
		role = db.NullUserRole{
			UserRole: parsedRole,
			Valid:    true,
		}
	} else {
		role = db.NullUserRole{
			Valid: false,
		}
	}

	users, err := server.store.FindNearbyUsers(ctx, db.FindNearbyUsersParams{
		Latitude:                      latitude,
		Longitude:                     longitude,
		ExcludeUserID:                 userID,
		RadiusMeters:                  req.RadiusMeters,
		Role:                          role,
		LimitCount:                    req.PageSize,
		OffsetCount:                   offset,
		RejectedResendCooldownSeconds: rejectedConnectionResendCooldownSeconds(),
	})

	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "NEARBY_SEARCH_FAILED", "Unable to search nearby users right now.", withRetryable(true))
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
		writeCatalogError(ctx, http.StatusInternalServerError, "NEARBY_SEARCH_FAILED", "Unable to search nearby users right now.", withRetryable(true))
		return
	}

	nearbyUsers := make([]NearbyUserResponse, len(users))
	for i, user := range users {
		res := NearbyUserResponse{
			ID:                       user.ID,
			FirstName:                user.FirstName,
			LastName:                 user.LastName,
			ProfilePictureURL:        nullStringPtr(user.ProfilePictureUrl),
			Email:                    user.Email,
			Gender:                   user.Gender,
			Role:                     user.Role,
			Goals:                    user.Goals,
			ConnectionStatus:         user.ConnectionStatus,
			CanSendConnectionRequest: user.CanSendConnectionRequest,
		}
		if m, ok := nullableInterfaceFloat64(user.DistanceMeters); ok {
			km := m / 1000
			res.DistanceMeters = &m
			res.DistanceKm = &km
		}
		if connectionTypeValue := nullStringPtr(user.ConnectionType); connectionTypeValue != nil && strings.TrimSpace(*connectionTypeValue) != "" {
			connectionType := db.ConnectionType(*connectionTypeValue)
			res.ConnectionType = &connectionType
		}
		if retryAt, ok := rejectedConnectionRetryAtFromNullTime(user.LastRejectedAt); ok {
			if remaining := retryAt.Sub(time.Now()); remaining > 0 {
				retryAtString := retryAt.Format(time.RFC3339)
				retryAfterSeconds := int64((remaining + time.Second - 1) / time.Second)
				res.ConnectionRequestRetryAfterAt = &retryAtString
				res.ConnectionRequestRetryAfterSeconds = &retryAfterSeconds
			}
		}

		nearbyUsers[i] = res
	}

	data := buildPaginatedData(nearbyUsers, int64(req.Page), int64(req.PageSize), total)
	data["users"] = nearbyUsers

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Nearby users found",
		Data:    data,
	})
}
