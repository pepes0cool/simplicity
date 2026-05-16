package api

import (
	"context"
	"database/sql"
	"errors"
	"net/http"
	"sort"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

const (
	consumerTierFree   = "FREE"
	consumerTierPlus   = "PLUS"
	subscriptionActive = "ACTIVE"
	subscriptionNone   = "INACTIVE"
)

var errFeatureAccessDenied = errors.New("feature access denied")

type entitlementFeatureResponse struct {
	DisplayName              string     `json:"display_name"`
	Description              string     `json:"description"`
	Enabled                  bool       `json:"enabled"`
	SourceTypes              []string   `json:"source_types,omitempty"`
	TemporaryUnlockExpiresAt *time.Time `json:"temporary_unlock_expires_at,omitempty"`
	RemainingCredits         int32      `json:"remaining_credits"`
}

type entitlementSubscriptionResponse struct {
	HasActiveSubscription bool       `json:"has_active_subscription"`
	Tier                  string     `json:"tier"`
	Status                string     `json:"status"`
	SubscriptionID        *int32     `json:"subscription_id,omitempty"`
	PlanID                *int32     `json:"plan_id,omitempty"`
	PlanName              *string    `json:"plan_name,omitempty"`
	EndsAt                *time.Time `json:"ends_at,omitempty"`
	AutoRenew             bool       `json:"auto_renew"`
}

type meEntitlementsResponse struct {
	ConsumerTier string                                `json:"consumer_tier"`
	Role         db.UserRole                           `json:"role"`
	Subscription entitlementSubscriptionResponse       `json:"subscription"`
	Features     map[string]entitlementFeatureResponse `json:"features"`
}

type entitlementResolutionInput struct {
	Role                db.UserRole
	Catalog             []db.SubscriptionFeature
	ActiveSubscriptions []db.ListActiveSubscriptionEntitlementsForUserRow
	FeatureGrants       []db.FeatureEntitlementGrant
	FeatureCredits      []db.FeatureCreditGrant
}

type featureStateAccumulator struct {
	DisplayName              string
	Description              string
	Enabled                  bool
	TemporaryUnlockExpiresAt *time.Time
	RemainingCredits         int32
	SourceSet                map[string]struct{}
}

func (server *Server) getMyEntitlements(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	response, err := server.resolveEffectiveEntitlements(ctx, payload.User.ID, payload.User.Role)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, response)
}

func (server *Server) resolveEffectiveEntitlements(ctx context.Context, userID int32, role db.UserRole) (meEntitlementsResponse, error) {
	now := time.Now().UTC()

	catalog, err := server.store.ListSubscriptionFeatures(ctx)
	if err != nil {
		return meEntitlementsResponse{}, err
	}

	activeSubscriptions, err := server.store.ListActiveSubscriptionEntitlementsForUser(ctx, db.ListActiveSubscriptionEntitlementsForUserParams{
		UserID: userID,
		NowTs:  sql.NullTime{Time: now, Valid: true},
	})
	if err != nil {
		return meEntitlementsResponse{}, err
	}

	featureGrants, err := server.store.ListActiveFeatureEntitlementGrantsForUser(ctx, db.ListActiveFeatureEntitlementGrantsForUserParams{
		UserID: userID,
		NowTs:  now,
	})
	if err != nil {
		return meEntitlementsResponse{}, err
	}

	featureCredits, err := server.store.ListActiveFeatureCreditGrantsForUser(ctx, db.ListActiveFeatureCreditGrantsForUserParams{
		UserID: userID,
		NowTs:  now,
	})
	if err != nil {
		return meEntitlementsResponse{}, err
	}

	return buildEffectiveEntitlements(entitlementResolutionInput{
		Role:                role,
		Catalog:             catalog,
		ActiveSubscriptions: activeSubscriptions,
		FeatureGrants:       featureGrants,
		FeatureCredits:      featureCredits,
	}), nil
}

func buildEffectiveEntitlements(input entitlementResolutionInput) meEntitlementsResponse {
	catalogByKey := make(map[string]db.SubscriptionFeature, len(input.Catalog))
	featureStates := make(map[string]*featureStateAccumulator, len(input.Catalog))

	for _, feature := range input.Catalog {
		catalogByKey[feature.MachineName] = feature
		featureStates[feature.MachineName] = &featureStateAccumulator{
			DisplayName: feature.DisplayName,
			Description: feature.Description,
			SourceSet:   make(map[string]struct{}),
		}
	}

	subscriptionResponse := entitlementSubscriptionResponse{
		HasActiveSubscription: false,
		Tier:                  consumerTierFree,
		Status:                subscriptionNone,
	}
	consumerTier := consumerTierFree

	if len(input.ActiveSubscriptions) > 0 {
		primary := input.ActiveSubscriptions[0]
		consumerTier = consumerTierPlus
		subscriptionResponse.HasActiveSubscription = true
		subscriptionResponse.Tier = consumerTierPlus
		subscriptionResponse.Status = subscriptionActive
		subscriptionResponse.SubscriptionID = pointerToInt32(primary.SubscriptionID)
		subscriptionResponse.PlanID = pointerToInt32(primary.PlanID)
		subscriptionResponse.PlanName = pointerToString(primary.PlanName)
		subscriptionResponse.AutoRenew = primary.AutoRenew
		if primary.EndDate.Valid {
			endsAt := primary.EndDate.Time
			subscriptionResponse.EndsAt = &endsAt
		}

		for _, subscription := range input.ActiveSubscriptions {
			for _, featureKey := range subscription.Features {
				state := ensureFeatureState(featureStates, catalogByKey, featureKey)
				state.Enabled = true
				state.SourceSet[string(db.EntitlementSourceTypeSUBSCRIPTION)] = struct{}{}
			}
		}
	}

	for _, grant := range input.FeatureGrants {
		state := ensureFeatureState(featureStates, catalogByKey, grant.FeatureMachineName)
		state.Enabled = true
		state.SourceSet[string(grant.SourceType)] = struct{}{}
		if grant.ExpiresAt.Valid {
			expiresAt := grant.ExpiresAt.Time
			if state.TemporaryUnlockExpiresAt == nil || expiresAt.After(*state.TemporaryUnlockExpiresAt) {
				state.TemporaryUnlockExpiresAt = &expiresAt
			}
		}
	}

	for _, credit := range input.FeatureCredits {
		state := ensureFeatureState(featureStates, catalogByKey, credit.FeatureMachineName)
		state.Enabled = true
		state.RemainingCredits += credit.RemainingCredits
		state.SourceSet[string(credit.SourceType)] = struct{}{}
	}

	features := make(map[string]entitlementFeatureResponse, len(featureStates))
	for key, state := range featureStates {
		features[key] = entitlementFeatureResponse{
			DisplayName:              state.DisplayName,
			Description:              state.Description,
			Enabled:                  state.Enabled,
			SourceTypes:              orderedSourceTypes(state.SourceSet),
			TemporaryUnlockExpiresAt: state.TemporaryUnlockExpiresAt,
			RemainingCredits:         state.RemainingCredits,
		}
	}

	return meEntitlementsResponse{
		ConsumerTier: consumerTier,
		Role:         input.Role,
		Subscription: subscriptionResponse,
		Features:     features,
	}
}

func ensureFeatureState(states map[string]*featureStateAccumulator, catalog map[string]db.SubscriptionFeature, featureKey string) *featureStateAccumulator {
	if state, ok := states[featureKey]; ok {
		return state
	}

	state := &featureStateAccumulator{
		DisplayName: featureKey,
		SourceSet:   make(map[string]struct{}),
	}
	if feature, ok := catalog[featureKey]; ok {
		state.DisplayName = feature.DisplayName
		state.Description = feature.Description
	}

	states[featureKey] = state
	return state
}

func orderedSourceTypes(sourceSet map[string]struct{}) []string {
	if len(sourceSet) == 0 {
		return nil
	}

	order := []string{
		string(db.EntitlementSourceTypeSUBSCRIPTION),
		string(db.EntitlementSourceTypeVOUCHER),
		string(db.EntitlementSourceTypeCHALLENGE),
		string(db.EntitlementSourceTypeADMIN),
	}

	sourceTypes := make([]string, 0, len(sourceSet))
	for _, candidate := range order {
		if _, ok := sourceSet[candidate]; ok {
			sourceTypes = append(sourceTypes, candidate)
		}
	}

	extras := make([]string, 0)
	for candidate := range sourceSet {
		if !containsString(sourceTypes, candidate) {
			extras = append(extras, candidate)
		}
	}
	if len(extras) > 0 {
		sort.Strings(extras)
		sourceTypes = append(sourceTypes, extras...)
	}

	return sourceTypes
}

func containsString(values []string, target string) bool {
	for _, value := range values {
		if value == target {
			return true
		}
	}
	return false
}

type featureAccessDecision struct {
	CreditGrantID    int64
	RemainingCredits int32
}

func (decision featureAccessDecision) hasConsumableCredit() bool {
	return decision.CreditGrantID > 0 && decision.RemainingCredits > 0
}

func (server *Server) resolveFeatureAccessForUse(
	ctx context.Context,
	userID int32,
	featureKey string,
) (featureAccessDecision, error) {
	now := time.Now().UTC()

	activeSubscriptions, err := server.store.ListActiveSubscriptionEntitlementsForUser(ctx, db.ListActiveSubscriptionEntitlementsForUserParams{
		UserID: userID,
		NowTs:  sql.NullTime{Time: now, Valid: true},
	})
	if err != nil {
		return featureAccessDecision{}, err
	}
	for _, subscription := range activeSubscriptions {
		if containsString(subscription.Features, featureKey) {
			return featureAccessDecision{}, nil
		}
	}

	featureGrants, err := server.store.ListActiveFeatureEntitlementGrantsForUser(ctx, db.ListActiveFeatureEntitlementGrantsForUserParams{
		UserID: userID,
		NowTs:  now,
	})
	if err != nil {
		return featureAccessDecision{}, err
	}
	for _, grant := range featureGrants {
		if grant.FeatureMachineName == featureKey {
			return featureAccessDecision{}, nil
		}
	}

	featureCredits, err := server.store.ListActiveFeatureCreditGrantsForUser(ctx, db.ListActiveFeatureCreditGrantsForUserParams{
		UserID: userID,
		NowTs:  now,
	})
	if err != nil {
		return featureAccessDecision{}, err
	}
	for _, credit := range featureCredits {
		if credit.FeatureMachineName != featureKey || credit.RemainingCredits <= 0 {
			continue
		}
		return featureAccessDecision{
			CreditGrantID:    credit.ID,
			RemainingCredits: credit.RemainingCredits,
		}, nil
	}

	return featureAccessDecision{}, errFeatureAccessDenied
}

func consumeFeatureCreditInTx(
	ctx context.Context,
	q db.Querier,
	decision featureAccessDecision,
) error {
	if !decision.hasConsumableCredit() {
		return nil
	}

	grant, err := q.GetFeatureCreditGrant(ctx, decision.CreditGrantID)
	if err != nil {
		return err
	}
	if grant.RemainingCredits <= 0 {
		return errFeatureAccessDenied
	}

	_, err = q.UpdateFeatureCreditGrantRemainingCredits(ctx, db.UpdateFeatureCreditGrantRemainingCreditsParams{
		ID:               grant.ID,
		RemainingCredits: grant.RemainingCredits - 1,
	})
	return err
}
