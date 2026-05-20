package api

import (
	"database/sql"
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
)

// getLatestPersonalizationLog returns the most recent personalization decision
// log for the authenticated user, explaining "why" the AI made a plan decision.
// The user identity is taken exclusively from the auth token.
func (server *Server) getLatestPersonalizationLog(ctx *gin.Context) {
	payload := ctx.MustGet(authorizationPayloadKey).(*token.Payload)
	userID := payload.User.ID

	log, err := server.store.GetLatestPersonalizationLog(ctx, userID)
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, errorResponse(err))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, log)
}

// getPersonalizationLogByPlanID returns the personalization decision log for a
// specific plan owned by the authenticated user. The plan id comes from the
// path; the user identity comes exclusively from the auth token.
func (server *Server) getPersonalizationLogByPlanID(ctx *gin.Context) {
	payload := ctx.MustGet(authorizationPayloadKey).(*token.Payload)
	userID := payload.User.ID

	planID, err := strconv.ParseInt(ctx.Param("plan_id"), 10, 32)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	log, err := server.store.GetPersonalizationLogByPlanID(ctx, db.GetPersonalizationLogByPlanIDParams{
		UserID: userID,
		PlanID: sql.NullInt32{Int32: int32(planID), Valid: true},
	})
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, errorResponse(err))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, log)
}
