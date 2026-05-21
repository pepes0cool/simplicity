package api

import (
	"database/sql"
	"fmt"
	"net/http"
	"strconv"
	"time"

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

// suggestionRecentWindow bounds how far back resolved suggestions are returned by
// the listing endpoint, alongside all currently pending suggestions.
const suggestionRecentWindow = 30 * 24 * time.Hour

// listPersonalizationSuggestions returns the authenticated user's pending
// suggestions plus recently resolved ones, newest first.
func (server *Server) listPersonalizationSuggestions(ctx *gin.Context) {
	payload := ctx.MustGet(authorizationPayloadKey).(*token.Payload)
	userID := payload.User.ID

	suggestions, err := server.store.ListUserSuggestions(ctx, db.ListUserSuggestionsParams{
		UserID: userID,
		Since:  time.Now().Add(-suggestionRecentWindow),
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, gin.H{"suggestions": suggestions})
}

type suggestionOutcomeRequest struct {
	Outcome string `json:"outcome" binding:"required"`
	Reason  string `json:"reason"`
}

// validSuggestionOutcomes are the terminal states a user can move a suggestion to.
var validSuggestionOutcomes = map[string]bool{
	"accepted":  true,
	"rejected":  true,
	"dismissed": true,
}

const featureAIPersonalizationApply = "ai_personalization_apply"

// submitSuggestionOutcome records the user's response to a suggestion. Only the
// owner may resolve a suggestion; a suggestion owned by another user (or an
// unknown id) returns 404.
func (server *Server) submitSuggestionOutcome(ctx *gin.Context) {
	payload := ctx.MustGet(authorizationPayloadKey).(*token.Payload)
	userID := payload.User.ID

	id, err := strconv.ParseInt(ctx.Param("id"), 10, 64)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	var req suggestionOutcomeRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	if !validSuggestionOutcomes[req.Outcome] {
		ctx.JSON(http.StatusBadRequest, errorResponse(fmt.Errorf("invalid outcome %q: must be one of accepted, rejected, dismissed", req.Outcome)))
		return
	}

	existing, err := server.store.GetSuggestionByID(ctx, id)
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, errorResponse(err))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	if existing.UserID != userID {
		ctx.JSON(http.StatusNotFound, errorResponse(sql.ErrNoRows))
		return
	}

	if req.Outcome == "accepted" {
		_, err := server.resolveFeatureAccessForUse(ctx, userID, featureAIPersonalizationApply)
		if err != nil {
			if err == errFeatureAccessDenied {
				writeCatalogError(
					ctx,
					http.StatusForbidden,
					"FEATURE_ACCESS_REQUIRED",
					"AI personalization apply requires a Plus membership or an active temporary unlock.",
				)
				return
			}
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
	}

	reason := sql.NullString{}
	if req.Reason != "" {
		reason = sql.NullString{String: req.Reason, Valid: true}
	}

	updated, err := server.store.UpdateSuggestionOutcome(ctx, db.UpdateSuggestionOutcomeParams{
		ID:            id,
		UserID:        userID,
		Status:        req.Outcome,
		OutcomeReason: reason,
	})
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, errorResponse(err))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, updated)
}

type evaluatePersonalizationRequest struct {
	UserID int32 `json:"user_id"`
	All    bool  `json:"all"`
}

// adminEvaluatePersonalization is a manual trigger for the personalization
// evaluator. It evaluates a single user (when user_id is set) or every active
// user (when all is true). Admin-only via route grouping.
func (server *Server) adminEvaluatePersonalization(ctx *gin.Context) {
	var req evaluatePersonalizationRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	if !req.All && req.UserID <= 0 {
		ctx.JSON(http.StatusBadRequest, errorResponse(fmt.Errorf("provide user_id or set all=true")))
		return
	}

	var userIDs []int32
	if req.All {
		const pageSize = 500
		var offset int32
		for {
			users, err := server.store.ListActiveUsers(ctx, db.ListActiveUsersParams{
				LimitCount:  pageSize,
				OffsetCount: offset,
			})
			if err != nil {
				ctx.JSON(http.StatusInternalServerError, errorResponse(err))
				return
			}
			for _, u := range users {
				userIDs = append(userIDs, u.ID)
			}
			if len(users) < pageSize {
				break
			}
			offset += pageSize
		}
	} else {
		userIDs = []int32{req.UserID}
	}

	results := make([]PersonalizationEvalResult, 0, len(userIDs))
	var totalGenerated int
	for _, uid := range userIDs {
		res, err := server.evaluateUserPersonalization(ctx, uid)
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		totalGenerated += res.Generated
		results = append(results, res)
	}

	ctx.JSON(http.StatusOK, gin.H{
		"evaluated_users": len(userIDs),
		"total_generated": totalGenerated,
		"results":         results,
	})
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
