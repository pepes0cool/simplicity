package api

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type AdminCreateChallengeRewardRequest struct {
	Title            string `json:"title" binding:"required"`
	Description      string `json:"description"`
	TriggerType      string `json:"trigger_type" binding:"required,oneof=CHECKIN_DAYS TOTAL_VALUE CHALLENGE_COMPLETION"`
	TriggerThreshold *int32 `json:"trigger_threshold"`
	RewardType       string `json:"reward_type" binding:"required,oneof=FEATURE_UNLOCK AI_CREDITS"`
	FeatureKey       string `json:"feature_key" binding:"required"`
	DurationDays     *int32 `json:"duration_days"`
	DurationHours    *int32 `json:"duration_hours"`
	CreditAmount     *int32 `json:"credit_amount"`
	SortOrder        *int32 `json:"sort_order"`
}

type challengeRewardResponse struct {
	ID                 int64   `json:"id"`
	Title              string  `json:"title"`
	Description        *string `json:"description,omitempty"`
	TriggerType        string  `json:"trigger_type"`
	TriggerThreshold   *int32  `json:"trigger_threshold,omitempty"`
	RewardType         string  `json:"reward_type"`
	FeatureKey         string  `json:"feature_key"`
	FeatureDisplayName string  `json:"feature_display_name"`
	DurationDays       *int32  `json:"duration_days,omitempty"`
	DurationHours      *int32  `json:"duration_hours,omitempty"`
	CreditAmount       *int32  `json:"credit_amount,omitempty"`
	ProgressCurrent    int64   `json:"progress_current"`
	ProgressTarget     int64   `json:"progress_target"`
	Eligible           bool    `json:"eligible"`
	Claimed            bool    `json:"claimed"`
	ClaimedAt          *string `json:"claimed_at,omitempty"`
	GrantedExpiresAt   *string `json:"granted_expires_at,omitempty"`
	GrantedCredits     *int32  `json:"granted_credits,omitempty"`
}

type challengeGrantedRewardResponse struct {
	ID                 int64   `json:"id"`
	Title              string  `json:"title"`
	Description        *string `json:"description,omitempty"`
	RewardType         string  `json:"reward_type"`
	FeatureKey         string  `json:"feature_key"`
	FeatureDisplayName string  `json:"feature_display_name"`
	GrantedExpiresAt   *string `json:"granted_expires_at,omitempty"`
	GrantedCredits     *int32  `json:"granted_credits,omitempty"`
}

type challengeRewardClaimMetadata struct {
	RewardType       string  `json:"reward_type,omitempty"`
	FeatureKey       string  `json:"feature_key,omitempty"`
	GrantedExpiresAt *string `json:"granted_expires_at,omitempty"`
	GrantedCredits   *int32  `json:"granted_credits,omitempty"`
}

type challengeRewardGrantResult struct {
	Reward challengeRewardResponse
	Grant  challengeGrantedRewardResponse
}

type challengeRewardProgressState struct {
	Current  int64
	Target   int64
	Eligible bool
}

func buildChallengeRewardResponses(
	challenge db.Challenge,
	rewardRows []db.ChallengeReward,
	claimRows []db.ChallengeRewardClaim,
	progress challengeProgressResponse,
	featureCatalog map[string]db.SubscriptionFeature,
) []challengeRewardResponse {
	claimsByRewardID := make(map[int64]db.ChallengeRewardClaim, len(claimRows))
	for _, claim := range claimRows {
		claimsByRewardID[claim.ChallengeRewardID] = claim
	}

	items := make([]challengeRewardResponse, 0, len(rewardRows))
	for _, reward := range rewardRows {
		progressState := computeChallengeRewardProgress(challenge, reward, progress)
		item := challengeRewardResponse{
			ID:                 reward.ID,
			Title:              reward.Title,
			Description:        nullStringPtr(reward.Description),
			TriggerType:        string(reward.TriggerType),
			TriggerThreshold:   challengeNullInt32Ptr(reward.TriggerThreshold),
			RewardType:         string(reward.RewardType),
			FeatureKey:         reward.FeatureMachineName,
			FeatureDisplayName: rewardFeatureDisplayName(reward.FeatureMachineName, featureCatalog),
			DurationDays:       challengeNullInt32Ptr(reward.DurationDays),
			DurationHours:      challengeNullInt32Ptr(reward.DurationHours),
			CreditAmount:       challengeNullInt32Ptr(reward.CreditAmount),
			ProgressCurrent:    progressState.Current,
			ProgressTarget:     progressState.Target,
			Eligible:           progressState.Eligible,
		}

		if claim, ok := claimsByRewardID[reward.ID]; ok {
			item.Claimed = true
			claimedAt := formatUTCTimestamp(claim.ClaimedAt)
			item.ClaimedAt = &claimedAt
			if metadata := parseChallengeRewardClaimMetadata(claim.Metadata); metadata != nil {
				item.GrantedExpiresAt = metadata.GrantedExpiresAt
				item.GrantedCredits = metadata.GrantedCredits
			}
		}

		items = append(items, item)
	}

	return items
}

func computeChallengeRewardProgress(
	challenge db.Challenge,
	reward db.ChallengeReward,
	progress challengeProgressResponse,
) challengeRewardProgressState {
	switch reward.TriggerType {
	case db.ChallengeRewardTriggerTypeCHECKINDAYS:
		target := int64(0)
		if reward.TriggerThreshold.Valid {
			target = int64(reward.TriggerThreshold.Int32)
		}
		return challengeRewardProgressState{
			Current:  progress.CheckinDays,
			Target:   target,
			Eligible: target > 0 && progress.CheckinDays >= target,
		}
	case db.ChallengeRewardTriggerTypeTOTALVALUE:
		target := int64(0)
		if reward.TriggerThreshold.Valid {
			target = int64(reward.TriggerThreshold.Int32)
		}
		return challengeRewardProgressState{
			Current:  progress.TotalValue,
			Target:   target,
			Eligible: target > 0 && progress.TotalValue >= target,
		}
	default:
		target := challengeCompletionTarget(challenge, reward)
		return challengeRewardProgressState{
			Current:  progress.CheckinDays,
			Target:   target,
			Eligible: target > 0 && progress.CheckinDays >= target,
		}
	}
}

func challengeCompletionTarget(challenge db.Challenge, reward db.ChallengeReward) int64 {
	if reward.TriggerThreshold.Valid && reward.TriggerThreshold.Int32 > 0 {
		return int64(reward.TriggerThreshold.Int32)
	}

	start := utcDate(challenge.StartsAt)
	end := utcDate(challenge.EndsAt)
	if end.Before(start) {
		return 1
	}

	days := int64(end.Sub(start)/(24*time.Hour)) + 1
	if days < 1 {
		return 1
	}
	return days
}

func rewardFeatureDisplayName(featureKey string, catalog map[string]db.SubscriptionFeature) string {
	if feature, ok := catalog[featureKey]; ok && strings.TrimSpace(feature.DisplayName) != "" {
		return feature.DisplayName
	}
	return humanizeFeatureKey(featureKey)
}

func humanizeFeatureKey(featureKey string) string {
	parts := strings.Split(strings.TrimSpace(featureKey), "_")
	words := make([]string, 0, len(parts))
	for _, part := range parts {
		part = strings.TrimSpace(part)
		if part == "" {
			continue
		}
		words = append(words, strings.ToUpper(part[:1])+strings.ToLower(part[1:]))
	}
	if len(words) == 0 {
		return featureKey
	}
	return strings.Join(words, " ")
}

func parseChallengeRewardClaimMetadata(raw json.RawMessage) *challengeRewardClaimMetadata {
	if len(raw) == 0 {
		return nil
	}
	var metadata challengeRewardClaimMetadata
	if err := json.Unmarshal(raw, &metadata); err != nil {
		return nil
	}
	return &metadata
}

func (server *Server) buildRewardFeatureCatalog(ctx context.Context) (map[string]db.SubscriptionFeature, error) {
	features, err := server.store.ListSubscriptionFeatures(ctx)
	if err != nil {
		return nil, err
	}

	catalog := make(map[string]db.SubscriptionFeature, len(features))
	for _, feature := range features {
		catalog[feature.MachineName] = feature
	}
	return catalog, nil
}

func (server *Server) listChallengeRewardsForChallenge(
	ctx context.Context,
	challengeID int32,
) ([]db.ChallengeReward, error) {
	return server.store.ListChallengeRewardsByChallengeID(ctx, challengeID)
}

func (server *Server) grantChallengeRewardsTx(
	ctx context.Context,
	q db.Querier,
	challenge db.Challenge,
	userID int32,
	progress challengeProgressResponse,
	featureCatalog map[string]db.SubscriptionFeature,
	now time.Time,
) ([]challengeRewardGrantResult, error) {
	rewardRows, err := q.ListChallengeRewardsByChallengeID(ctx, challenge.ID)
	if err != nil {
		return nil, err
	}
	if len(rewardRows) == 0 {
		return nil, nil
	}

	claimRows, err := q.ListChallengeRewardClaimsByChallengeAndUser(ctx, db.ListChallengeRewardClaimsByChallengeAndUserParams{
		ChallengeID: challenge.ID,
		UserID:      userID,
	})
	if err != nil {
		return nil, err
	}

	claimedRewardIDs := make(map[int64]struct{}, len(claimRows))
	for _, claim := range claimRows {
		claimedRewardIDs[claim.ChallengeRewardID] = struct{}{}
	}

	results := make([]challengeRewardGrantResult, 0)
	for _, reward := range rewardRows {
		if _, alreadyClaimed := claimedRewardIDs[reward.ID]; alreadyClaimed {
			continue
		}

		progressState := computeChallengeRewardProgress(challenge, reward, progress)
		if !progressState.Eligible {
			continue
		}

		sourceReference := challengeRewardSourceReference(challenge.ID, reward.ID, userID)
		claim, err := q.CreateChallengeRewardClaim(ctx, db.CreateChallengeRewardClaimParams{
			ChallengeRewardID: reward.ID,
			ChallengeID:       challenge.ID,
			UserID:            userID,
			SourceReference:   sourceReference,
			ClaimedAt:         now,
			Metadata:          json.RawMessage(`{}`),
		})
		if err != nil {
			if errors.Is(err, sql.ErrNoRows) {
				continue
			}
			return nil, err
		}

		claimMetadata, responseReward, responseGrant, err := createChallengeRewardGrantTx(ctx, q, reward, claim, featureCatalog, userID, now)
		if err != nil {
			return nil, err
		}

		if reward.RewardType == db.ChallengeRewardTypeFEATUREUNLOCK {
			entitlementMetadata, err := json.Marshal(claimMetadata)
			if err != nil {
				return nil, err
			}
			entitlementGrant, err := q.CreateFeatureEntitlementGrant(ctx, db.CreateFeatureEntitlementGrantParams{
				UserID:              userID,
				FeatureMachineName:  reward.FeatureMachineName,
				SourceType:          db.EntitlementSourceTypeCHALLENGE,
				SourceReference:     sourceReference,
				VoucherRedemptionID: sql.NullInt64{},
				GrantedByUserID:     sql.NullInt32{},
				StartsAt:            now,
				ExpiresAt:           challengeRewardExpiry(reward, now),
				Metadata:            entitlementMetadata,
			})
			if err != nil {
				return nil, err
			}

			if _, err := q.FinalizeChallengeRewardClaim(ctx, db.FinalizeChallengeRewardClaimParams{
				ID:                        claim.ID,
				FeatureEntitlementGrantID: sql.NullInt64{Int64: entitlementGrant.ID, Valid: true},
				FeatureCreditGrantID:      sql.NullInt64{},
				Metadata:                  entitlementMetadata,
			}); err != nil {
				return nil, err
			}
		} else {
			creditMetadata, err := json.Marshal(claimMetadata)
			if err != nil {
				return nil, err
			}
			creditAmount := reward.CreditAmount.Int32
			creditGrant, err := q.CreateFeatureCreditGrant(ctx, db.CreateFeatureCreditGrantParams{
				UserID:              userID,
				FeatureMachineName:  reward.FeatureMachineName,
				SourceType:          db.EntitlementSourceTypeCHALLENGE,
				SourceReference:     sourceReference,
				VoucherRedemptionID: sql.NullInt64{},
				GrantedByUserID:     sql.NullInt32{},
				TotalCredits:        creditAmount,
				RemainingCredits:    creditAmount,
				StartsAt:            now,
				ExpiresAt:           sql.NullTime{},
				Metadata:            creditMetadata,
			})
			if err != nil {
				return nil, err
			}

			if _, err := q.FinalizeChallengeRewardClaim(ctx, db.FinalizeChallengeRewardClaimParams{
				ID:                        claim.ID,
				FeatureEntitlementGrantID: sql.NullInt64{},
				FeatureCreditGrantID:      sql.NullInt64{Int64: creditGrant.ID, Valid: true},
				Metadata:                  creditMetadata,
			}); err != nil {
				return nil, err
			}
		}

		responseReward.Claimed = true
		claimedAt := formatUTCTimestamp(now)
		responseReward.ClaimedAt = &claimedAt
		responseReward.ProgressCurrent = progressState.Current
		responseReward.ProgressTarget = progressState.Target
		responseReward.Eligible = true
		responseReward.Claimed = true

		results = append(results, challengeRewardGrantResult{
			Reward: responseReward,
			Grant:  responseGrant,
		})
	}

	return results, nil
}

func createChallengeRewardGrantTx(
	_ context.Context,
	_ db.Querier,
	reward db.ChallengeReward,
	claim db.ChallengeRewardClaim,
	featureCatalog map[string]db.SubscriptionFeature,
	_ int32,
	now time.Time,
) (challengeRewardClaimMetadata, challengeRewardResponse, challengeGrantedRewardResponse, error) {
	featureDisplayName := rewardFeatureDisplayName(reward.FeatureMachineName, featureCatalog)
	responseReward := challengeRewardResponse{
		ID:                 reward.ID,
		Title:              reward.Title,
		Description:        nullStringPtr(reward.Description),
		TriggerType:        string(reward.TriggerType),
		TriggerThreshold:   challengeNullInt32Ptr(reward.TriggerThreshold),
		RewardType:         string(reward.RewardType),
		FeatureKey:         reward.FeatureMachineName,
		FeatureDisplayName: featureDisplayName,
		DurationDays:       challengeNullInt32Ptr(reward.DurationDays),
		DurationHours:      challengeNullInt32Ptr(reward.DurationHours),
		CreditAmount:       challengeNullInt32Ptr(reward.CreditAmount),
	}
	responseGrant := challengeGrantedRewardResponse{
		ID:                 reward.ID,
		Title:              reward.Title,
		Description:        nullStringPtr(reward.Description),
		RewardType:         string(reward.RewardType),
		FeatureKey:         reward.FeatureMachineName,
		FeatureDisplayName: featureDisplayName,
	}

	metadata := challengeRewardClaimMetadata{
		RewardType: string(reward.RewardType),
		FeatureKey: reward.FeatureMachineName,
	}
	if reward.RewardType == db.ChallengeRewardTypeFEATUREUNLOCK {
		expiresAt := challengeRewardExpiry(reward, now)
		expiresAtValue := nullTimeValuePtr(expiresAt)
		responseReward.Claimed = true
		responseReward.ClaimedAt = pointerToStringValue(formatUTCTimestamp(claim.ClaimedAt))
		responseReward.GrantedExpiresAt = timePtrToFormattedString(expiresAtValue)
		responseGrant.GrantedExpiresAt = timePtrToFormattedString(expiresAtValue)
		metadata.GrantedExpiresAt = timePtrToFormattedString(expiresAtValue)
		return metadata, responseReward, responseGrant, nil
	}

	if !reward.CreditAmount.Valid || reward.CreditAmount.Int32 <= 0 {
		return challengeRewardClaimMetadata{}, challengeRewardResponse{}, challengeGrantedRewardResponse{}, fmt.Errorf("challenge reward %d is missing credit_amount", reward.ID)
	}

	credits := reward.CreditAmount.Int32
	responseReward.Claimed = true
	responseReward.ClaimedAt = pointerToStringValue(formatUTCTimestamp(claim.ClaimedAt))
	responseReward.GrantedCredits = &credits
	responseGrant.GrantedCredits = &credits
	metadata.GrantedCredits = &credits
	return metadata, responseReward, responseGrant, nil
}

func challengeRewardExpiry(reward db.ChallengeReward, now time.Time) sql.NullTime {
	if reward.DurationDays.Valid && reward.DurationDays.Int32 > 0 {
		return sql.NullTime{Time: now.Add(time.Duration(reward.DurationDays.Int32) * 24 * time.Hour), Valid: true}
	}
	if reward.DurationHours.Valid && reward.DurationHours.Int32 > 0 {
		return sql.NullTime{Time: now.Add(time.Duration(reward.DurationHours.Int32) * time.Hour), Valid: true}
	}
	return sql.NullTime{}
}

func challengeRewardSourceReference(challengeID int32, rewardID int64, userID int32) string {
	return fmt.Sprintf("challenge_reward:%d:%d:%d", challengeID, rewardID, userID)
}

func timePtrToFormattedString(value *time.Time) *string {
	if value == nil {
		return nil
	}
	formatted := formatUTCTimestamp(*value)
	return &formatted
}

func pointerToStringValue(value string) *string {
	if strings.TrimSpace(value) == "" {
		return nil
	}
	return &value
}

func challengeNullInt32Ptr(value sql.NullInt32) *int32 {
	if !value.Valid {
		return nil
	}
	v := value.Int32
	return &v
}

func normalizeChallengeRewardSummary(
	challenge db.Challenge,
	rewards []challengeRewardResponse,
) (*string, *string) {
	title := nullStringPtr(challenge.RewardTitle)
	description := nullStringPtr(challenge.RewardDescription)
	if title != nil || description != nil {
		return title, description
	}
	if len(rewards) == 0 {
		return nil, nil
	}
	return &rewards[0].Title, rewards[0].Description
}

func (server *Server) validateChallengeRewardRequest(
	ctx context.Context,
	q db.Querier,
	req AdminCreateChallengeRewardRequest,
) (db.CreateChallengeRewardParams, error) {
	featureKey := strings.TrimSpace(req.FeatureKey)
	if featureKey == "" {
		return db.CreateChallengeRewardParams{}, errors.New("feature_key is required")
	}
	if _, err := q.GetSubscriptionFeature(ctx, featureKey); err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return db.CreateChallengeRewardParams{}, errors.New("feature_key is invalid")
		}
		return db.CreateChallengeRewardParams{}, err
	}

	triggerType := db.ChallengeRewardTriggerType(req.TriggerType)
	rewardType := db.ChallengeRewardType(req.RewardType)
	params := db.CreateChallengeRewardParams{
		Title:              strings.TrimSpace(req.Title),
		Description:        sql.NullString{String: strings.TrimSpace(req.Description), Valid: strings.TrimSpace(req.Description) != ""},
		TriggerType:        triggerType,
		TriggerThreshold:   sql.NullInt32{},
		RewardType:         rewardType,
		FeatureMachineName: featureKey,
		DurationDays:       sql.NullInt32{},
		DurationHours:      sql.NullInt32{},
		CreditAmount:       sql.NullInt32{},
		SortOrder:          valueOrZero(req.SortOrder),
		IsActive:           true,
		Metadata:           json.RawMessage(`{}`),
	}

	if params.Title == "" {
		return db.CreateChallengeRewardParams{}, errors.New("reward title is required")
	}

	if triggerType == db.ChallengeRewardTriggerTypeCHECKINDAYS || triggerType == db.ChallengeRewardTriggerTypeTOTALVALUE {
		if req.TriggerThreshold == nil || *req.TriggerThreshold <= 0 {
			return db.CreateChallengeRewardParams{}, errors.New("trigger_threshold must be greater than 0")
		}
		params.TriggerThreshold = sql.NullInt32{Int32: *req.TriggerThreshold, Valid: true}
	} else if req.TriggerThreshold != nil {
		if *req.TriggerThreshold <= 0 {
			return db.CreateChallengeRewardParams{}, errors.New("trigger_threshold must be greater than 0")
		}
		params.TriggerThreshold = sql.NullInt32{Int32: *req.TriggerThreshold, Valid: true}
	}

	switch rewardType {
	case db.ChallengeRewardTypeFEATUREUNLOCK:
		if req.CreditAmount != nil {
			return db.CreateChallengeRewardParams{}, errors.New("credit_amount is not allowed for feature unlock rewards")
		}
		if req.DurationDays != nil && req.DurationHours != nil {
			return db.CreateChallengeRewardParams{}, errors.New("only one of duration_days or duration_hours may be set")
		}
		if req.DurationDays == nil && req.DurationHours == nil {
			return db.CreateChallengeRewardParams{}, errors.New("duration_days or duration_hours is required for feature unlock rewards")
		}
		if req.DurationDays != nil {
			if *req.DurationDays <= 0 {
				return db.CreateChallengeRewardParams{}, errors.New("duration_days must be greater than 0")
			}
			params.DurationDays = sql.NullInt32{Int32: *req.DurationDays, Valid: true}
		}
		if req.DurationHours != nil {
			if *req.DurationHours <= 0 {
				return db.CreateChallengeRewardParams{}, errors.New("duration_hours must be greater than 0")
			}
			params.DurationHours = sql.NullInt32{Int32: *req.DurationHours, Valid: true}
		}
	case db.ChallengeRewardTypeAICREDITS:
		if req.DurationDays != nil || req.DurationHours != nil {
			return db.CreateChallengeRewardParams{}, errors.New("duration_days and duration_hours are not allowed for ai credit rewards")
		}
		if req.CreditAmount == nil || *req.CreditAmount <= 0 {
			return db.CreateChallengeRewardParams{}, errors.New("credit_amount must be greater than 0")
		}
		params.CreditAmount = sql.NullInt32{Int32: *req.CreditAmount, Valid: true}
	default:
		return db.CreateChallengeRewardParams{}, errors.New("reward_type is invalid")
	}

	return params, nil
}
