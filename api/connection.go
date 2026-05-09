package api

import (
	"database/sql"
	"errors"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type getConnectionsRequest struct {
	Type string `form:"type" binding:"omitempty,oneof=FRIEND TRAINER_CLIENT NUTRITIONIST_CLIENT"`
}

type initiateConnectionReq struct {
	TargetID       int32  `json:"target_id" binding:"required,min=1"`
	ConnectionType string `json:"connection_type" binding:"required,oneof=FRIEND TRAINER_CLIENT NUTRITIONIST_CLIENT"`
	Notes          string `json:"notes"`
}

type updateConnectionURI struct {
	UserID int32 `uri:"user_id" binding:"required,min=1"`
}

// --- Response types ---

// connectionResponse is the clean response for a single connection record.
type connectionResponse struct {
	ID             int32  `json:"id"`
	Status         string `json:"status"`
	ConnectionType string `json:"connection_type"`
	InitiatedBy    int32  `json:"initiated_by"`
	CreatedAt      string `json:"created_at"`
	UpdatedAt      string `json:"updated_at"`
}

// connectedUserResponse is the clean response for an active connection with user info.
type connectedUserResponse struct {
	ConnectionID      int32   `json:"connection_id"`
	ConnectionType    string  `json:"connection_type"`
	ConnectedUserID   int32   `json:"connected_user_id"`
	FirstName         string  `json:"first_name"`
	LastName          string  `json:"last_name"`
	ProfilePictureUrl *string `json:"profile_picture_url"`
	Role              string  `json:"role"`
	ConnectedAt       string  `json:"connected_at"`
}

// pendingRequestResponse is the clean response for an incoming pending request.
type pendingRequestResponse struct {
	ConnectionID      int32   `json:"connection_id"`
	ConnectionType    string  `json:"connection_type"`
	RequesterID       int32   `json:"requester_id"`
	FirstName         string  `json:"first_name"`
	LastName          string  `json:"last_name"`
	ProfilePictureUrl *string `json:"profile_picture_url"`
	Role              string  `json:"role"`
	Note              *string `json:"note"`
	RequestedAt       string  `json:"requested_at"`
}

// --- Mapping helpers ---

func mapConnectionResponse(c db.UserConnection) connectionResponse {
	return connectionResponse{
		ID:             c.ID,
		Status:         string(c.Status),
		ConnectionType: string(c.ConnectionType),
		InitiatedBy:    c.InitiatedBy,
		CreatedAt:      formatNullTime(c.CreatedAt),
		UpdatedAt:      formatNullTime(c.UpdatedAt),
	}
}

func mapConnectedUserResponse(row db.GetUserConnectionsRow) connectedUserResponse {
	return connectedUserResponse{
		ConnectionID:      row.ID,
		ConnectionType:    string(row.ConnectionType),
		ConnectedUserID:   row.ConnectedUserID,
		FirstName:         row.FirstName,
		LastName:          row.LastName,
		ProfilePictureUrl: nullStringPtr(row.ProfilePictureUrl),
		Role:              string(row.Role),
		ConnectedAt:       formatNullTime(row.CreatedAt),
	}
}

func mapPendingRequestResponse(row db.GetPendingConnectionRequestsRow) pendingRequestResponse {
	return pendingRequestResponse{
		ConnectionID:      row.ID,
		ConnectionType:    string(row.ConnectionType),
		RequesterID:       row.RequesterID,
		FirstName:         row.FirstName,
		LastName:          row.LastName,
		ProfilePictureUrl: nullStringPtr(row.ProfilePictureUrl),
		Role:              string(row.Role),
		Note:              nullStringPtr(row.RequesterNote),
		RequestedAt:       formatNullTime(row.CreatedAt),
	}
}

// formatNullTime returns an ISO 8601 string or empty string for invalid times.
func formatNullTime(t sql.NullTime) string {
	if !t.Valid {
		return ""
	}
	return t.Time.Format(time.RFC3339)
}

// nullStringPtr returns a *string from nullable database values.
func nullStringPtr(value interface{}) *string {
	switch v := value.(type) {
	case sql.NullString:
		if !v.Valid {
			return nil
		}
		return &v.String
	case string:
		return &v
	case []byte:
		s := string(v)
		return &s
	default:
		return nil
	}
}

// --- Handlers ---

// GetConnections godoc
// @Summary Get active connections
// @Description Get a list of active connections for the logged in user
// @Tags connection
// @Accept json
// @Produce json
// @Param type query string false "Connection Type Filter" Enums(FRIEND, TRAINER_CLIENT, NUTRITIONIST_CLIENT)
// @Success 200 {object} ResponseAPI
// @Failure 400 {object} map[string]string
// @Failure 500 {object} map[string]string
// @Router /api/connections [get]
func (server *Server) GetConnections(ctx *gin.Context) {
	var req getConnectionsRequest
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	var connectionType db.NullConnectionType
	if req.Type != "" {
		connectionType = db.NullConnectionType{
			ConnectionType: db.ConnectionType(req.Type),
			Valid:          true,
		}
	}

	connections, err := server.store.GetUserConnections(ctx, db.GetUserConnectionsParams{
		UserID:         payload.User.ID,
		ConnectionType: connectionType,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	result := make([]connectedUserResponse, 0, len(connections))
	for _, conn := range connections {
		result = append(result, mapConnectedUserResponse(conn))
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"items":       result,
			"connections": result,
		},
	})
}

// GetPendingRequests godoc
// @Summary Get pending incoming requests
// @Description Get a list of pending connection requests directed to the logged in user
// @Tags connection
// @Accept json
// @Produce json
// @Success 200 {object} ResponseAPI
// @Failure 500 {object} map[string]string
// @Router /api/connections/requests [get]
func (server *Server) GetPendingRequests(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	requests, err := server.store.GetPendingConnectionRequests(ctx, payload.User.ID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	result := make([]pendingRequestResponse, 0, len(requests))
	for _, row := range requests {
		result = append(result, mapPendingRequestResponse(row))
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"items":    result,
			"requests": result,
		},
	})
}

// InitiateConnection godoc
// @Summary Initiate a connection request
// @Description Send a connection request to another user
// @Tags connection
// @Accept json
// @Produce json
// @Param req body initiateConnectionReq true "Initiate Connection Request"
// @Success 201 {object} ResponseAPI
// @Failure 400 {object} map[string]string
// @Failure 404 {object} map[string]string
// @Failure 500 {object} map[string]string
// @Router /api/connections/request [post]
func (server *Server) InitiateConnection(ctx *gin.Context) {
	var req initiateConnectionReq
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if payload.User.ID == req.TargetID {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "cannot connect with yourself"})
		return
	}

	targetUser, err := server.store.GetUserById(ctx, req.TargetID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "target user not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	// Validate roles match the requested connection type
	requesterRole := payload.User.Role
	targetRole := targetUser.Role
	connType := db.ConnectionType(req.ConnectionType)

	switch connType {
	case db.ConnectionTypeTRAINERCLIENT:
		// One must be TRAINER, the other must be USER
		isValid := (requesterRole == db.UserRoleTRAINER && targetRole == db.UserRoleUSER) ||
			(requesterRole == db.UserRoleUSER && targetRole == db.UserRoleTRAINER)
		if !isValid {
			ctx.JSON(http.StatusBadRequest, gin.H{"error": "TRAINER_CLIENT connection requires one trainer and one regular user"})
			return
		}
	case db.ConnectionTypeNUTRITIONISTCLIENT:
		// One must be NUTRITIONIST, the other must be USER
		isValid := (requesterRole == db.UserRoleNUTRITIONIST && targetRole == db.UserRoleUSER) ||
			(requesterRole == db.UserRoleUSER && targetRole == db.UserRoleNUTRITIONIST)
		if !isValid {
			ctx.JSON(http.StatusBadRequest, gin.H{"error": "NUTRITIONIST_CLIENT connection requires one nutritionist and one regular user"})
			return
		}
	}

	// Check for existing connection between the two users
	conn, err := server.store.GetConnection(ctx, db.GetConnectionParams{
		User1: payload.User.ID,
		User2: req.TargetID,
	})
	if err == nil {
		if conn.Status == db.ConnectionStatusPENDING {
			ctx.JSON(http.StatusBadRequest, gin.H{"error": "connection request is pending"})
			return
		}
		if conn.Status == db.ConnectionStatusACTIVE {
			ctx.JSON(http.StatusBadRequest, gin.H{"error": "you are already connected to this user"})
			return
		}
		if conn.Status == db.ConnectionStatusBLOCKED {
			ctx.JSON(http.StatusForbidden, gin.H{"error": "this user has blocked you or you have blocked this user"})
			return
		}
		if conn.Status == db.ConnectionStatusREJECTED {
			retryAt, retryAfterSeconds, blocked := rejectedConnectionCooldownRemaining(conn, time.Now())
			if blocked {
				payload := buildCatalogErrorPayload(catalogErrorSpec{
					Code:    "CONNECTION_REQUEST_REJECTED_COOLDOWN",
					Message: "This connection request was recently declined. Try again after the cooldown period.",
				}, requestIDFromContext(ctx))
				payload["error"] = "connection request was recently rejected"
				payload["retry_after_seconds"] = retryAfterSeconds
				payload["retry_after_at"] = retryAt.Format(time.RFC3339)
				ctx.JSON(http.StatusTooManyRequests, payload)
				return
			}

			reopened, reopenErr := server.store.ReopenRejectedConnectionRequest(ctx, db.ReopenRejectedConnectionRequestParams{
				RequesterID:    payload.User.ID,
				TargetID:       req.TargetID,
				ConnectionType: connType,
				Notes:          sql.NullString{String: req.Notes, Valid: req.Notes != ""},
			})
			if reopenErr != nil {
				ctx.JSON(http.StatusInternalServerError, errorResponse(reopenErr))
				return
			}

			mapped := mapConnectionResponse(reopened)
			server.notifyConnectionRequestReceived(ctx, payload.User.ToDBUser(), req.TargetID, connType)
			ctx.JSON(http.StatusCreated, ResponseAPI{
				Success: true,
				Message: "Connection request sent successfully",
				Data: map[string]interface{}{
					"connection": mapped,
				},
			})
			return
		}

		ctx.JSON(http.StatusBadRequest, gin.H{"error": "connection already exists with status: " + string(conn.Status)})
		return
	}

	if !errors.Is(err, sql.ErrNoRows) {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	arg := db.CreateConnectionRequestParams{
		RequesterID:    payload.User.ID,
		TargetID:       req.TargetID,
		ConnectionType: db.ConnectionType(req.ConnectionType),
		Notes:          sql.NullString{String: req.Notes, Valid: req.Notes != ""},
	}

	connection, err := server.store.CreateConnectionRequest(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	mapped := mapConnectionResponse(connection)
	server.notifyConnectionRequestReceived(ctx, payload.User.ToDBUser(), req.TargetID, connType)
	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "Connection request sent successfully",
		Data: map[string]interface{}{
			"connection": mapped,
		},
	})
}

// AcceptConnection godoc
// @Summary Accept a connection request
// @Description Accept a pending connection request from another user
// @Tags connection
// @Produce json
// @Param user_id path int true "User ID"
// @Success 200 {object} ResponseAPI
// @Failure 400 {object} map[string]string
// @Failure 403 {object} map[string]string
// @Failure 404 {object} map[string]string
// @Failure 500 {object} map[string]string
// @Router /api/connections/{user_id}/accept [put]
func (server *Server) AcceptConnection(ctx *gin.Context) {
	server.updateConnectionStatus(ctx, db.ConnectionStatusACTIVE)
}

// RejectConnection godoc
// @Summary Reject a connection request
// @Description Reject a pending connection request from another user
// @Tags connection
// @Produce json
// @Param user_id path int true "User ID"
// @Success 200 {object} ResponseAPI
// @Failure 400 {object} map[string]string
// @Failure 403 {object} map[string]string
// @Failure 404 {object} map[string]string
// @Failure 500 {object} map[string]string
// @Router /api/connections/{user_id}/reject [put]
func (server *Server) RejectConnection(ctx *gin.Context) {
	var req updateConnectionURI
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	authPayload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	// 1. Get connection to verify it exists and check initiator
	conn, err := server.store.GetConnection(ctx, db.GetConnectionParams{
		User1: authPayload.User.ID,
		User2: req.UserID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "connection request not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if conn.Status != db.ConnectionStatusPENDING {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "connection is not pending"})
		return
	}

	if conn.InitiatedBy == authPayload.User.ID {
		ctx.JSON(http.StatusForbidden, gin.H{"error": "you cannot reject your own connection request"})
		return
	}

	// 2. Delete the pending connection
	deleted, err := server.store.DeletePendingConnection(ctx, db.DeletePendingConnectionParams{
		User1: authPayload.User.ID,
		User2: req.UserID,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Connection request rejected",
		Data: map[string]interface{}{
			"connection": mapConnectionResponse(deleted),
		},
	})
}

// DisconnectConnection godoc
// @Summary Disconnect an active connection
// @Description Disconnect from an active connection. Either participant can disconnect.
// @Tags connection
// @Produce json
// @Param user_id path int true "Connected User ID"
// @Success 200 {object} ResponseAPI
// @Failure 400 {object} map[string]string
// @Failure 404 {object} map[string]string
// @Failure 500 {object} map[string]string
// @Router /api/connections/{user_id} [delete]
func (server *Server) DisconnectConnection(ctx *gin.Context) {
	var req updateConnectionURI
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	authPayload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if authPayload.User.ID == req.UserID {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "cannot disconnect from yourself"})
		return
	}

	conn, err := server.store.GetConnection(ctx, db.GetConnectionParams{
		User1: authPayload.User.ID,
		User2: req.UserID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "active connection not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if conn.Status != db.ConnectionStatusACTIVE {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "connection is not active"})
		return
	}

	deleted, err := server.store.DeleteActiveConnection(ctx, db.DeleteActiveConnectionParams{
		User1: authPayload.User.ID,
		User2: req.UserID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusBadRequest, gin.H{"error": "connection is not active"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Connection disconnected successfully",
		Data: map[string]interface{}{
			"connection": mapConnectionResponse(deleted),
		},
	})
}

// CancelConnectionRequest godoc
// @Summary Cancel a pending outgoing connection request
// @Description Cancel a pending connection request initiated by the logged in user
// @Tags connection
// @Produce json
// @Param user_id path int true "Target User ID"
// @Success 200 {object} ResponseAPI
// @Failure 400 {object} map[string]string
// @Failure 403 {object} map[string]string
// @Failure 404 {object} map[string]string
// @Failure 500 {object} map[string]string
// @Router /api/connections/{user_id}/request [delete]
func (server *Server) CancelConnectionRequest(ctx *gin.Context) {
	var req updateConnectionURI
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	authPayload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	conn, err := server.store.GetConnection(ctx, db.GetConnectionParams{
		User1: authPayload.User.ID,
		User2: req.UserID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "connection request not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if conn.Status != db.ConnectionStatusPENDING {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "connection is not pending"})
		return
	}

	if conn.InitiatedBy != authPayload.User.ID {
		ctx.JSON(http.StatusForbidden, gin.H{"error": "only the request initiator can cancel this connection request"})
		return
	}

	deleted, err := server.store.DeletePendingConnectionRequest(ctx, db.DeletePendingConnectionRequestParams{
		SenderID: authPayload.User.ID,
		TargetID: req.UserID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "connection request not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Connection request cancelled successfully",
		Data: map[string]interface{}{
			"connection": mapConnectionResponse(deleted),
		},
	})
}

func (server *Server) updateConnectionStatus(ctx *gin.Context, status db.ConnectionStatus) {
	var req updateConnectionURI
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	authPayload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	conn, err := server.store.GetConnection(ctx, db.GetConnectionParams{
		User1: authPayload.User.ID,
		User2: req.UserID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "connection request not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if conn.Status != db.ConnectionStatusPENDING {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "connection is not pending"})
		return
	}

	if conn.InitiatedBy == authPayload.User.ID {
		ctx.JSON(http.StatusForbidden, gin.H{"error": "you cannot participate on your own initialization request to change status"})
		return
	}

	arg := db.UpdateConnectionStatusParams{
		Status: status,
		User1:  authPayload.User.ID,
		User2:  req.UserID,
	}

	updated, err := server.store.UpdateConnectionStatus(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	switch status {
	case db.ConnectionStatusACTIVE:
		server.notifyConnectionRequestAccepted(ctx, authPayload.User.ToDBUser(), conn.InitiatedBy, conn.ConnectionType)
	case db.ConnectionStatusREJECTED:
		server.notifyConnectionRequestRejected(ctx, authPayload.User.ToDBUser(), conn.InitiatedBy, conn.ConnectionType)
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Connection status updated successfully",
		Data: map[string]interface{}{
			"connection": mapConnectionResponse(updated),
		},
	})
}
