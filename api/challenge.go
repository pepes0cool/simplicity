package api

import (
	"database/sql"
	"errors"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type challengeSummaryResponse struct {
	ID               int32   `json:"id"`
	Slug             string  `json:"slug"`
	Title            string  `json:"title"`
	Description      *string `json:"description"`
	Kind             string  `json:"kind"`
	Visibility       string  `json:"visibility"`
	StartsAt         string  `json:"starts_at"`
	EndsAt           string  `json:"ends_at"`
	IsActive         bool    `json:"is_active"`
	ParticipantCount int64   `json:"participant_count"`
	Joined           bool    `json:"joined"`
}

type challengeProgressCheckinResponse struct {
	CheckinDate string  `json:"checkin_date"`
	Value       int32   `json:"value"`
	Note        *string `json:"note"`
	CreatedAt   string  `json:"created_at"`
}

type challengeLeaderboardEntryResponse struct {
	Rank              int64   `json:"rank"`
	UserID            int32   `json:"user_id"`
	FirstName         string  `json:"first_name"`
	LastName          string  `json:"last_name"`
	ProfilePictureURL *string `json:"profile_picture_url"`
	CheckinDays       int64   `json:"checkin_days"`
	TotalValue        int64   `json:"total_value"`
	LastCheckinDate   string  `json:"last_checkin_date"`
}

type challengeCheckinRequest struct {
	Value *int32  `json:"value"`
	Note  *string `json:"note"`
}

func (server *Server) ListChallenges(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	page, pageSize, ok := parsePageAndSize(ctx, 1, 20, 100)
	if !ok {
		return
	}
	offset := (page - 1) * pageSize
	nowTS := utcDateTime(time.Now().UTC())

	challenges, err := server.store.ListActiveChallenges(ctx, db.ListActiveChallengesParams{
		NowTs:  nowTS,
		Offset: int32(offset),
		Limit:  int32(pageSize),
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_LIST_FAILED", "Unable to load challenges right now.", withRetryable(true))
		return
	}

	total, err := server.store.CountActiveChallenges(ctx, nowTS)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_LIST_FAILED", "Unable to load challenges right now.", withRetryable(true))
		return
	}

	items := make([]challengeSummaryResponse, 0, len(challenges))
	for _, challenge := range challenges {
		participantCount, countErr := server.store.CountParticipants(ctx, challenge.ID)
		if countErr != nil {
			writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_LIST_FAILED", "Unable to load challenges right now.", withRetryable(true))
			return
		}

		joined := false
		participant, participantErr := server.store.GetParticipant(ctx, db.GetParticipantParams{
			ChallengeID: challenge.ID,
			UserID:      payload.User.ID,
		})
		if participantErr == nil {
			joined = strings.EqualFold(participant.Status, "JOINED")
		} else if !errors.Is(participantErr, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_LIST_FAILED", "Unable to load challenges right now.", withRetryable(true))
			return
		}

		items = append(items, challengeSummaryResponse{
			ID:               challenge.ID,
			Slug:             challenge.Slug,
			Title:            challenge.Title,
			Description:      nullStringPtr(challenge.Description),
			Kind:             challenge.Kind,
			Visibility:       challenge.Visibility,
			StartsAt:         formatUTCTimestamp(challenge.StartsAt),
			EndsAt:           formatUTCTimestamp(challenge.EndsAt),
			IsActive:         challenge.IsActive,
			ParticipantCount: participantCount,
			Joined:           joined,
		})
	}

	data := buildPaginatedData(items, page, pageSize, total)
	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data:    data,
	})
}

func (server *Server) JoinChallenge(ctx *gin.Context) {
	challengeID, ok := parseChallengeIDParam(ctx)
	if !ok {
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	challenge, ok := server.getChallengeOrWriteError(ctx, challengeID, "CHALLENGE_JOIN_FAILED", "Unable to join the challenge right now.")
	if !ok {
		return
	}

	if !ensureChallengeAcceptingAction(ctx, challenge, utcDateTime(time.Now().UTC())) {
		return
	}

	existing, getErr := server.store.GetParticipant(ctx, db.GetParticipantParams{
		ChallengeID: challengeID,
		UserID:      payload.User.ID,
	})
	if getErr == nil {
		if strings.EqualFold(existing.Status, "JOINED") {
			participantCount, countErr := server.store.CountParticipants(ctx, challengeID)
			if countErr != nil {
				writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_JOIN_FAILED", "Unable to join the challenge right now.", withRetryable(true))
				return
			}
			ctx.JSON(http.StatusOK, ResponseAPI{
				Success: true,
				Message: "Already joined.",
				Data: map[string]interface{}{
					"challenge_id":      challengeID,
					"joined":            true,
					"participant_count": participantCount,
				},
			})
			return
		}
		// V1 does not model leave/rejoin flow yet; treat existing participant as already joined.
		participantCount, countErr := server.store.CountParticipants(ctx, challengeID)
		if countErr != nil {
			writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_JOIN_FAILED", "Unable to join the challenge right now.", withRetryable(true))
			return
		}
		ctx.JSON(http.StatusOK, ResponseAPI{
			Success: true,
			Message: "Already joined.",
			Data: map[string]interface{}{
				"challenge_id":      challengeID,
				"joined":            true,
				"participant_count": participantCount,
			},
		})
		return
	}
	if !errors.Is(getErr, sql.ErrNoRows) {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_JOIN_FAILED", "Unable to join the challenge right now.", withRetryable(true))
		return
	}

	_, createErr := server.store.CreateParticipant(ctx, db.CreateParticipantParams{
		ChallengeID: challengeID,
		UserID:      payload.User.ID,
		Status: sql.NullString{
			String: "JOINED",
			Valid:  true,
		},
	})
	if createErr != nil {
		if isUniqueViolation(createErr) {
			participantCount, countErr := server.store.CountParticipants(ctx, challengeID)
			if countErr != nil {
				writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_JOIN_FAILED", "Unable to join the challenge right now.", withRetryable(true))
				return
			}
			ctx.JSON(http.StatusOK, ResponseAPI{
				Success: true,
				Message: "Already joined.",
				Data: map[string]interface{}{
					"challenge_id":      challengeID,
					"joined":            true,
					"participant_count": participantCount,
				},
			})
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_JOIN_FAILED", "Unable to join the challenge right now.", withRetryable(true))
		return
	}

	participantCount, countErr := server.store.CountParticipants(ctx, challengeID)
	if countErr != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_JOIN_FAILED", "Unable to join the challenge right now.", withRetryable(true))
		return
	}

	server.notifyChallengeJoinConfirmed(ctx, payload.User.ToDBUser(), challengeID, challenge.Title)

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Joined challenge successfully.",
		Data: map[string]interface{}{
			"challenge_id":      challengeID,
			"joined":            true,
			"participant_count": participantCount,
		},
	})
}

func (server *Server) CheckinChallenge(ctx *gin.Context) {
	challengeID, ok := parseChallengeIDParam(ctx)
	if !ok {
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	var req challengeCheckinRequest
	if bindErr := ctx.ShouldBindJSON(&req); bindErr != nil && !errors.Is(bindErr, io.EOF) {
		ctx.JSON(http.StatusBadRequest, errorResponse(bindErr))
		return
	}

	value := int32(1)
	if req.Value != nil {
		value = *req.Value
	}
	if value < 0 {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("value"))
		return
	}

	challenge, ok := server.getChallengeOrWriteError(ctx, challengeID, "CHALLENGE_CHECKIN_FAILED", "Unable to submit this check-in right now.")
	if !ok {
		return
	}

	if !ensureChallengeAcceptingAction(ctx, challenge, utcDateTime(time.Now().UTC())) {
		return
	}

	participant, participantErr := server.store.GetParticipant(ctx, db.GetParticipantParams{
		ChallengeID: challengeID,
		UserID:      payload.User.ID,
	})
	if participantErr != nil {
		if errors.Is(participantErr, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusForbidden, "CHALLENGE_JOIN_REQUIRED", "You need to join this challenge before checking in.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_CHECKIN_FAILED", "Unable to submit this check-in right now.", withRetryable(true))
		return
	}
	if !strings.EqualFold(participant.Status, "JOINED") {
		writeCatalogError(ctx, http.StatusForbidden, "CHALLENGE_JOIN_REQUIRED", "You need to join this challenge before checking in.")
		return
	}

	note := sql.NullString{}
	if req.Note != nil {
		note = sql.NullString{String: strings.TrimSpace(*req.Note), Valid: true}
	}

	nowUTC := utcDateTime(time.Now().UTC())
	checkinDate := utcDate(nowUTC)
	checkin, upsertErr := server.store.UpsertDailyCheckin(ctx, db.UpsertDailyCheckinParams{
		ChallengeID: challengeID,
		UserID:      payload.User.ID,
		CheckinDate: checkinDate,
		Value:       value,
		Note:        note,
	})
	if upsertErr != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_CHECKIN_FAILED", "Unable to submit this check-in right now.", withRetryable(true))
		return
	}

	streakDays, countErr := server.store.CountUserCheckins(ctx, db.CountUserCheckinsParams{
		ChallengeID: challengeID,
		UserID:      payload.User.ID,
	})
	if countErr != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_CHECKIN_FAILED", "Unable to submit this check-in right now.", withRetryable(true))
		return
	}

	totalValue, sumErr := server.store.SumUserCheckinValue(ctx, db.SumUserCheckinValueParams{
		ChallengeID: challengeID,
		UserID:      payload.User.ID,
	})
	if sumErr != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_CHECKIN_FAILED", "Unable to submit this check-in right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Check-in recorded.",
		Data: map[string]interface{}{
			"challenge_id": challengeID,
			"checkin_date": formatUTCDate(checkin.CheckinDate),
			"value":        checkin.Value,
			"streak_days":  streakDays,
			"total_value":  totalValue,
		},
	})
}

func (server *Server) GetChallengeProgress(ctx *gin.Context) {
	challengeID, ok := parseChallengeIDParam(ctx)
	if !ok {
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	_, ok = server.getChallengeOrWriteError(ctx, challengeID, "CHALLENGE_PROGRESS_FAILED", "Unable to load challenge progress right now.")
	if !ok {
		return
	}

	participantCount, countErr := server.store.CountParticipants(ctx, challengeID)
	if countErr != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_PROGRESS_FAILED", "Unable to load challenge progress right now.", withRetryable(true))
		return
	}

	participant, participantErr := server.store.GetParticipant(ctx, db.GetParticipantParams{
		ChallengeID: challengeID,
		UserID:      payload.User.ID,
	})
	if participantErr != nil {
		if errors.Is(participantErr, sql.ErrNoRows) {
			ctx.JSON(http.StatusOK, ResponseAPI{
				Success: true,
				Data: map[string]interface{}{
					"challenge_id":      challengeID,
					"joined":            false,
					"checkin_days":      int64(0),
					"total_value":       int64(0),
					"recent_checkins":   []challengeProgressCheckinResponse{},
					"participant_count": participantCount,
				},
			})
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_PROGRESS_FAILED", "Unable to load challenge progress right now.", withRetryable(true))
		return
	}

	joined := strings.EqualFold(participant.Status, "JOINED")
	if !joined {
		ctx.JSON(http.StatusOK, ResponseAPI{
			Success: true,
			Data: map[string]interface{}{
				"challenge_id":      challengeID,
				"joined":            false,
				"checkin_days":      int64(0),
				"total_value":       int64(0),
				"recent_checkins":   []challengeProgressCheckinResponse{},
				"participant_count": participantCount,
			},
		})
		return
	}

	checkinDays, daysErr := server.store.CountUserCheckins(ctx, db.CountUserCheckinsParams{
		ChallengeID: challengeID,
		UserID:      payload.User.ID,
	})
	if daysErr != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_PROGRESS_FAILED", "Unable to load challenge progress right now.", withRetryable(true))
		return
	}

	totalValue, sumErr := server.store.SumUserCheckinValue(ctx, db.SumUserCheckinValueParams{
		ChallengeID: challengeID,
		UserID:      payload.User.ID,
	})
	if sumErr != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_PROGRESS_FAILED", "Unable to load challenge progress right now.", withRetryable(true))
		return
	}

	recentRows, recentErr := server.store.ListUserCheckins(ctx, db.ListUserCheckinsParams{
		ChallengeID: challengeID,
		UserID:      payload.User.ID,
		Offset:      0,
		Limit:       14,
	})
	if recentErr != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_PROGRESS_FAILED", "Unable to load challenge progress right now.", withRetryable(true))
		return
	}

	recentCheckins := make([]challengeProgressCheckinResponse, 0, len(recentRows))
	for _, row := range recentRows {
		recentCheckins = append(recentCheckins, challengeProgressCheckinResponse{
			CheckinDate: formatUTCDate(row.CheckinDate),
			Value:       row.Value,
			Note:        nullStringPtr(row.Note),
			CreatedAt:   formatUTCTimestamp(row.CreatedAt),
		})
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"challenge_id":      challengeID,
			"joined":            true,
			"checkin_days":      checkinDays,
			"total_value":       totalValue,
			"recent_checkins":   recentCheckins,
			"participant_count": participantCount,
		},
	})
}

func (server *Server) GetChallengeLeaderboard(ctx *gin.Context) {
	challengeID, ok := parseChallengeIDParam(ctx)
	if !ok {
		return
	}

	if _, ok = server.getChallengeOrWriteError(ctx, challengeID, "CHALLENGE_LEADERBOARD_FAILED", "Unable to load leaderboard right now."); !ok {
		return
	}

	page, pageSize, valid := parsePageAndSize(ctx, 1, 20, 100)
	if !valid {
		return
	}
	offset := (page - 1) * pageSize

	total, countErr := server.store.CountLeaderboardEntries(ctx, challengeID)
	if countErr != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_LEADERBOARD_FAILED", "Unable to load leaderboard right now.", withRetryable(true))
		return
	}

	rows, listErr := server.store.LeaderboardByCheckins(ctx, db.LeaderboardByCheckinsParams{
		ChallengeID: challengeID,
		Offset:      int32(offset),
		Limit:       int32(pageSize),
	})
	if listErr != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "CHALLENGE_LEADERBOARD_FAILED", "Unable to load leaderboard right now.", withRetryable(true))
		return
	}

	items := make([]challengeLeaderboardEntryResponse, 0, len(rows))
	for i, row := range rows {
		rank := offset + int64(i) + 1
		items = append(items, challengeLeaderboardEntryResponse{
			Rank:              rank,
			UserID:            row.UserID,
			FirstName:         row.FirstName,
			LastName:          row.LastName,
			ProfilePictureURL: nullStringPtr(row.ProfilePictureUrl),
			CheckinDays:       row.CheckinDays,
			TotalValue:        row.TotalValue,
			LastCheckinDate:   formatUTCDate(row.LastCheckinDate),
		})
	}

	data := buildPaginatedData(items, page, pageSize, total)
	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data:    data,
	})
}

func parseChallengeIDParam(ctx *gin.Context) (int32, bool) {
	rawID := strings.TrimSpace(ctx.Param("id"))
	if rawID == "" {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("id"))
		return 0, false
	}
	parsed, err := strconv.ParseInt(rawID, 10, 32)
	if err != nil || parsed <= 0 {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("id"))
		return 0, false
	}
	return int32(parsed), true
}

func parsePageAndSize(ctx *gin.Context, defaultPage, defaultSize, maxSize int64) (int64, int64, bool) {
	page := defaultPage
	if rawPage := strings.TrimSpace(ctx.Query("page")); rawPage != "" {
		parsedPage, err := strconv.ParseInt(rawPage, 10, 64)
		if err != nil || parsedPage < 1 {
			writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("page"))
			return 0, 0, false
		}
		page = parsedPage
	}

	pageSize := defaultSize
	if rawPageSize := strings.TrimSpace(ctx.Query("page_size")); rawPageSize != "" {
		parsedPageSize, err := strconv.ParseInt(rawPageSize, 10, 64)
		if err != nil || parsedPageSize < 1 || parsedPageSize > maxSize {
			writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("page_size"))
			return 0, 0, false
		}
		pageSize = parsedPageSize
	}

	return page, pageSize, true
}

func (server *Server) getChallengeOrWriteError(ctx *gin.Context, challengeID int32, failureCode, failureMessage string) (db.Challenge, bool) {
	challenge, err := server.store.GetChallengeByID(ctx, challengeID)
	if err == nil {
		return challenge, true
	}
	if errors.Is(err, sql.ErrNoRows) {
		writeCatalogError(ctx, http.StatusNotFound, "CHALLENGE_NOT_FOUND", "Challenge was not found.")
		return db.Challenge{}, false
	}
	writeCatalogError(ctx, http.StatusInternalServerError, failureCode, failureMessage, withRetryable(true))
	return db.Challenge{}, false
}

func ensureChallengeAcceptingAction(ctx *gin.Context, challenge db.Challenge, nowUTC time.Time) bool {
	if !challenge.IsActive {
		writeCatalogError(ctx, http.StatusBadRequest, "CHALLENGE_INACTIVE", "Challenge is inactive.")
		return false
	}

	startsAt := utcDateTime(challenge.StartsAt)
	endsAt := utcDateTime(challenge.EndsAt)
	if nowUTC.Before(startsAt) {
		writeCatalogError(ctx, http.StatusBadRequest, "CHALLENGE_NOT_STARTED", "Challenge has not started yet.")
		return false
	}
	if nowUTC.After(endsAt) {
		writeCatalogError(ctx, http.StatusBadRequest, "CHALLENGE_ENDED", "Challenge has already ended.")
		return false
	}
	return true
}

func utcDateTime(value time.Time) time.Time {
	return time.Date(
		value.Year(),
		value.Month(),
		value.Day(),
		value.Hour(),
		value.Minute(),
		value.Second(),
		value.Nanosecond(),
		time.UTC,
	)
}

func utcDate(value time.Time) time.Time {
	v := utcDateTime(value)
	return time.Date(v.Year(), v.Month(), v.Day(), 0, 0, 0, 0, time.UTC)
}

func formatUTCTimestamp(value time.Time) string {
	return utcDateTime(value).Format(time.RFC3339)
}

func formatUTCDate(value interface{}) string {
	switch v := value.(type) {
	case time.Time:
		return utcDate(v).Format("2006-01-02")
	case sql.NullTime:
		if !v.Valid {
			return ""
		}
		return utcDate(v.Time).Format("2006-01-02")
	default:
		return ""
	}
}

type AdminCreateChallengeRequest struct {
	Slug          string    `json:"slug" binding:"required"`
	Title         string    `json:"title" binding:"required"`
	Description   string    `json:"description"`
	Kind          string    `json:"kind" binding:"required"`
	Visibility    string    `json:"visibility" binding:"required"`
	StartsAt      time.Time `json:"starts_at" binding:"required"`
	EndsAt        time.Time `json:"ends_at" binding:"required"`
	IsActive      *bool     `json:"is_active"`
	BossIDs       []int32   `json:"boss_ids"`
	SoundtrackIDs []int32   `json:"soundtrack_ids"`
}

func (server *Server) AdminCreateChallenge(ctx *gin.Context) {
	var req AdminCreateChallengeRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}

	challenge, err := server.store.CreateChallenge(ctx, db.CreateChallengeParams{
		Slug:        req.Slug,
		Title:       req.Title,
		Description: sql.NullString{String: req.Description, Valid: req.Description != ""},
		Kind:        req.Kind,
		Visibility:  req.Visibility,
		StartsAt:    req.StartsAt,
		EndsAt:      req.EndsAt,
		IsActive:    isActive,
		CreatedBy:   sql.NullInt32{Int32: payload.User.ID, Valid: true},
	})

	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	for _, bossID := range req.BossIDs {
		_ = server.store.CreateChallengeBoss(ctx, db.CreateChallengeBossParams{
			ChallengeID: challenge.ID,
			BossID:      bossID,
		})
	}

	for _, soundtrackID := range req.SoundtrackIDs {
		_ = server.store.CreateChallengeSoundtrack(ctx, db.CreateChallengeSoundtrackParams{
			ChallengeID:  challenge.ID,
			SoundtrackID: soundtrackID,
		})
	}

	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "Challenge created successfully",
		Data: map[string]interface{}{
			"challenge": challenge,
		},
	})
}
