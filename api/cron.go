package api

import (
	"context"
	"database/sql"
	"fmt"
	"log"
	"strings"
	"time"

	db "github.com/pepes0cool/simplicity/db/sqlc"
)

func (server *Server) startCronJobs() {
	if server == nil || server.store == nil {
		return
	}

	go func() {
		server.cleanPendingUploads()
		server.runSubscriptionMaintenanceJobs()
		server.runPersonalRecommendationJobs()
		server.runChallengeNotificationJobs()
		server.runPersonalizationEvaluationJobs(context.Background(), time.Now().UTC())

		// Run every hour
		ticker := time.NewTicker(1 * time.Hour)
		defer ticker.Stop()
		for {
			<-ticker.C
			server.cleanPendingUploads()
			server.runSubscriptionMaintenanceJobs()
			server.runChallengeNotificationJobs()
			server.runPersonalizationEvaluationJobs(context.Background(), time.Now().UTC())
		}
	}()
}

// personalizationEvalHourUTC is the single UTC hour each day at which the
// personalization evaluator runs. The cron loop fires hourly, so this guard
// ensures evaluation happens at most once per day and never spams suggestions.
const personalizationEvalHourUTC = 2

// personalizationCronSummary captures the structured outcome of one evaluator run.
type personalizationCronSummary struct {
	Ran              bool
	EvaluatedUsers   int
	Generated        int
	SkippedDuplicate int
	Errors           int
}

// personalizationCronEnabled reports whether the personalization evaluator is
// allowed to run, gated by the ENABLE_PERSONALIZATION_CRON config flag.
func (server *Server) personalizationCronEnabled() bool {
	if server == nil || server.util == nil {
		return false
	}
	return server.util.config.EnablePersonalizationCron
}

// runPersonalizationEvaluationJobs evaluates every active user once per day. It
// is safe to call hourly: the daily guard and config flag short-circuit most
// invocations. A single user's failure is logged and skipped so it cannot abort
// the whole run. Suggestion de-duplication is handled inside
// evaluateUserPersonalization (it skips creating a suggestion when a pending one
// of the same type already exists), so repeated runs do not create duplicates.
func (server *Server) runPersonalizationEvaluationJobs(ctx context.Context, nowUTC time.Time) personalizationCronSummary {
	var summary personalizationCronSummary
	if server == nil || server.store == nil {
		return summary
	}
	if !server.personalizationCronEnabled() {
		return summary
	}
	if nowUTC.Hour() != personalizationEvalHourUTC {
		return summary
	}

	summary.Ran = true

	const pageSize = int32(500)
	var offset int32
	for {
		users, err := server.store.ListActiveUsers(ctx, db.ListActiveUsersParams{
			LimitCount:  pageSize,
			OffsetCount: offset,
		})
		if err != nil {
			log.Printf("personalization cron: list active users failed at offset %d: %v", offset, err)
			break
		}
		for _, u := range users {
			res, err := server.evaluateUserPersonalization(ctx, u.ID)
			summary.EvaluatedUsers++
			if err != nil {
				summary.Errors++
				log.Printf("personalization cron: evaluate user %d failed: %v", u.ID, err)
				continue
			}
			summary.Generated += res.Generated
			summary.SkippedDuplicate += res.SkippedDuplicate
		}
		if int32(len(users)) < pageSize {
			break
		}
		offset += pageSize
	}

	log.Printf(
		"personalization cron: evaluated=%d generated=%d skipped_duplicate=%d errors=%d",
		summary.EvaluatedUsers, summary.Generated, summary.SkippedDuplicate, summary.Errors,
	)

	return summary
}

func (server *Server) cleanPendingUploads() {
	if server == nil || server.store == nil {
		return
	}

	ctx := context.Background()

	// 1. Clean Bosses
	bossUuids, err := server.store.ListPendingBosses(ctx)
	if err == nil && len(bossUuids) > 0 {
		for _, u := range bossUuids {
			// Delete all files with this boss UUID prefix
			prefix := fmt.Sprintf("static/bosses/%s/", u.String())
			if server.Cloud != nil && server.Cloud.S3Storage != nil {
				_ = server.Cloud.S3Storage.DeleteByPrefix(ctx, prefix)
			}
		}
		err = server.store.DeletePendingBosses(ctx)
		if err != nil {
			log.Printf("Failed to delete pending bosses from db: %v", err)
		} else {
			log.Printf("Cleaned %d orphaned pending bosses", len(bossUuids))
		}
	}

	// 2. Clean Soundtracks
	soundtrackUuids, err := server.store.ListPendingSoundtracks(ctx)
	if err == nil && len(soundtrackUuids) > 0 {
		for _, u := range soundtrackUuids {
			// Delete all files with this soundtrack UUID prefix
			prefix := fmt.Sprintf("static/soundtracks/%s/", u.String())
			if server.Cloud != nil && server.Cloud.S3Storage != nil {
				_ = server.Cloud.S3Storage.DeleteByPrefix(ctx, prefix)
			}
		}
		err = server.store.DeletePendingSoundtracks(ctx)
		if err != nil {
			log.Printf("Failed to delete pending soundtracks from db: %v", err)
		} else {
			log.Printf("Cleaned %d orphaned pending soundtracks", len(soundtrackUuids))
		}
	}
	// 3. Clean Heroes
	heroUuids, err := server.store.ListPendingHeroes(ctx)
	if err == nil && len(heroUuids) > 0 {
		for _, u := range heroUuids {
			// Delete all files with this hero UUID prefix
			prefix := fmt.Sprintf("static/heroes/%s/", u.String())
			if server.Cloud != nil && server.Cloud.S3Storage != nil {
				_ = server.Cloud.S3Storage.DeleteByPrefix(ctx, prefix)
			}
		}
		err = server.store.DeletePendingHeroes(ctx)
		if err != nil {
			log.Printf("Failed to delete pending heroes from db: %v", err)
		} else {
			log.Printf("Cleaned %d orphaned pending heroes", len(heroUuids))
		}
	}
}

func (server *Server) runChallengeNotificationJobs() {
	if server == nil || server.store == nil {
		return
	}

	ctx := context.Background()
	nowUTC := time.Now().UTC()

	server.sendChallengeEndingSoonNotifications(ctx, nowUTC)
	server.sendChallengeCompletedNotifications(ctx, nowUTC)
	server.sendChallengeMissedTodayNotifications(ctx, nowUTC)
	server.sendChallengeRecommendationNotifications(ctx, nowUTC)
}

func (server *Server) runSubscriptionMaintenanceJobs() {
	if server == nil || server.store == nil {
		return
	}

	ctx := context.Background()
	nowUTC := time.Now().UTC()

	server.sendSubscriptionRenewalNotifications(ctx, nowUTC)
	server.expireSubscriptions(ctx, nowUTC)
	server.expireStalePendingCheckouts(ctx, nowUTC)
}

func (server *Server) expireSubscriptions(ctx context.Context, nowUTC time.Time) {
	expired, err := server.store.ExpireActiveSubscriptionsDueBefore(ctx, sql.NullTime{Time: nowUTC, Valid: true})
	if err != nil {
		log.Printf("expire subscriptions failed: %v", err)
		return
	}
	if len(expired) > 0 {
		log.Printf("Expired %d subscriptions", len(expired))
		for _, subscription := range expired {
			plan, planErr := server.store.GetPlan(ctx, subscription.PlanID)
			if planErr != nil {
				log.Printf("load plan for expired subscription %d failed: %v", subscription.ID, planErr)
				continue
			}
			server.notifySubscriptionExpired(ctx, subscription.UserID, plan, subscription.ID)
		}
	}
}

func (server *Server) sendSubscriptionRenewalNotifications(ctx context.Context, nowUTC time.Time) {
	subscriptions, err := server.store.ListSubscriptionsEndingBetween(ctx, db.ListSubscriptionsEndingBetweenParams{
		StartTime: sql.NullTime{Time: nowUTC, Valid: true},
		EndTime:   sql.NullTime{Time: nowUTC.Add(72 * time.Hour), Valid: true},
	})
	if err != nil {
		log.Printf("list subscriptions ending soon failed: %v", err)
		return
	}

	since := nowUTC.Add(-24 * time.Hour)
	for _, subscription := range subscriptions {
		if !subscription.AutoRenew {
			continue
		}
		if server.hasRecentSubscriptionNotification(ctx, subscription.UserID, notificationTypeSubscriptionRenewalDue, subscription.ID, since) {
			continue
		}
		server.notifySubscriptionRenewalDue(ctx, subscription)
	}
}

func (server *Server) expireStalePendingCheckouts(ctx context.Context, nowUTC time.Time) {
	cutoff := nowUTC.Add(-checkoutSessionTTL)
	pending, err := server.store.ListExpiredPendingCheckouts(ctx, sql.NullTime{Time: cutoff, Valid: true})
	if err != nil {
		log.Printf("list stale pending checkouts failed: %v", err)
		return
	}

	for _, checkout := range pending {
		if err := server.cancelPendingCheckoutByIDs(ctx, checkout.SubscriptionID, checkout.PaymentID); err != nil {
			log.Printf("cancel stale pending checkout payment=%d subscription=%d failed: %v", checkout.PaymentID, checkout.SubscriptionID, err)
		}
	}
}

func (server *Server) sendChallengeEndingSoonNotifications(ctx context.Context, nowUTC time.Time) {
	challenges, err := server.store.ListChallengesEndingBetween(ctx, nowUTC, nowUTC.Add(24*time.Hour))
	if err != nil {
		log.Printf("list ending-soon challenges failed: %v", err)
		return
	}

	since := nowUTC.Add(-24 * time.Hour)
	for _, challenge := range challenges {
		userIDs, err := server.store.ListJoinedParticipantUserIDsByChallenge(ctx, challenge.ID)
		if err != nil {
			log.Printf("list joined participants for challenge %d failed: %v", challenge.ID, err)
			continue
		}
		for _, userID := range userIDs {
			if server.hasRecentChallengeNotification(ctx, userID, notificationTypeChallengeEndingSoon, challenge.ID, since) {
				continue
			}
			server.notifyChallengeEndingSoon(ctx, userID, challenge)
		}
	}
}

func (server *Server) sendChallengeCompletedNotifications(ctx context.Context, nowUTC time.Time) {
	challenges, err := server.store.ListChallengesEndedBetween(ctx, nowUTC.Add(-1*time.Hour), nowUTC)
	if err != nil {
		log.Printf("list completed challenges failed: %v", err)
		return
	}

	for _, challenge := range challenges {
		userIDs, err := server.store.ListJoinedParticipantUserIDsByChallenge(ctx, challenge.ID)
		if err != nil {
			log.Printf("list joined participants for completed challenge %d failed: %v", challenge.ID, err)
			continue
		}
		for _, userID := range userIDs {
			if server.hasRecentChallengeNotification(ctx, userID, notificationTypeChallengeCompleted, challenge.ID, challenge.EndsAt.Add(-1*time.Hour)) {
				continue
			}
			server.notifyChallengeCompleted(ctx, userID, challenge)
		}
	}
}

func (server *Server) sendChallengeMissedTodayNotifications(ctx context.Context, nowUTC time.Time) {
	if nowUTC.Hour() < 18 {
		return
	}

	challenges, err := server.listAllActiveChallenges(ctx, nowUTC)
	if err != nil {
		log.Printf("list active challenges for reminders failed: %v", err)
		return
	}

	todayUTC := utcDate(nowUTC)
	since := time.Date(todayUTC.Year(), todayUTC.Month(), todayUTC.Day(), 0, 0, 0, 0, time.UTC)
	for _, challenge := range challenges {
		userIDs, err := server.store.ListJoinedParticipantUserIDsByChallenge(ctx, challenge.ID)
		if err != nil {
			log.Printf("list joined participants for reminder challenge %d failed: %v", challenge.ID, err)
			continue
		}
		for _, userID := range userIDs {
			if server.userHasChallengeCheckinOnDate(ctx, challenge.ID, userID, todayUTC) {
				continue
			}
			if server.hasRecentChallengeNotification(ctx, userID, notificationTypeChallengeMissedToday, challenge.ID, since) {
				continue
			}
			server.notifyChallengeMissedToday(ctx, userID, challenge)
		}
	}
}

func (server *Server) sendChallengeRecommendationNotifications(ctx context.Context, nowUTC time.Time) {
	const recommendationHourUTC = 13
	const recommendationLimitPerChallenge = int32(50)

	if nowUTC.Hour() != recommendationHourUTC {
		return
	}

	challenges, err := server.listAllActiveChallenges(ctx, nowUTC)
	if err != nil {
		log.Printf("list active challenges for recommendations failed: %v", err)
		return
	}

	since := nowUTC.Add(-7 * 24 * time.Hour)
	dayStart := time.Date(nowUTC.Year(), nowUTC.Month(), nowUTC.Day(), 0, 0, 0, 0, time.UTC)
	for _, challenge := range challenges {
		if challenge.EndsAt.Before(nowUTC.Add(24 * time.Hour)) {
			continue
		}

		userIDs, err := server.store.ListChallengeRecommendationUserIDs(ctx, challenge.ID, recommendationLimitPerChallenge)
		if err != nil {
			log.Printf("list recommendation users for challenge %d failed: %v", challenge.ID, err)
			continue
		}
		for _, userID := range userIDs {
			if server.hasRecentAnyRecommendationNotification(ctx, userID, dayStart) {
				continue
			}
			if server.hasRecentChallengeNotification(ctx, userID, notificationTypeChallengeRecommended, challenge.ID, since) {
				continue
			}
			server.notifyChallengeRecommended(ctx, userID, challenge)
		}
	}
}

func (server *Server) runPersonalRecommendationJobs() {
	if server == nil || server.store == nil {
		return
	}

	ctx := context.Background()
	nowUTC := time.Now().UTC()
	server.sendPersonalRecommendationNotifications(ctx, nowUTC)
}

func (server *Server) sendPersonalRecommendationNotifications(ctx context.Context, nowUTC time.Time) {
	const recommendationHourUTC = 13
	const recommendationBatchLimit = int32(100)

	if nowUTC.Hour() != recommendationHourUTC {
		return
	}

	notifiedToday := map[int32]bool{}
	dayStart := time.Date(nowUTC.Year(), nowUTC.Month(), nowUTC.Day(), 0, 0, 0, 0, time.UTC)
	sinceEntity := nowUTC.Add(-7 * 24 * time.Hour)

	aiPlans, err := server.store.ListAIPlanRecommendationCandidates(ctx, recommendationBatchLimit)
	if err != nil {
		log.Printf("list AI plan recommendation candidates failed: %v", err)
	} else {
		for _, candidate := range aiPlans {
			if notifiedToday[candidate.UserID] || server.hasRecentAnyRecommendationNotification(ctx, candidate.UserID, dayStart) {
				notifiedToday[candidate.UserID] = true
				continue
			}
			if server.hasRecentEntityNotification(ctx, candidate.UserID, notificationTypeAIPlanRecommended, "ai_plan", candidate.Plan.ID, sinceEntity) {
				continue
			}
			server.notifyAIPlanRecommended(ctx, candidate.UserID, candidate.Plan)
			notifiedToday[candidate.UserID] = true
		}
	}

	mealPlans, err := server.store.ListMealPlanRecommendationCandidates(ctx, recommendationBatchLimit)
	if err != nil {
		log.Printf("list meal plan recommendation candidates failed: %v", err)
	} else {
		for _, candidate := range mealPlans {
			if notifiedToday[candidate.UserID] || server.hasRecentAnyRecommendationNotification(ctx, candidate.UserID, dayStart) {
				notifiedToday[candidate.UserID] = true
				continue
			}
			if server.hasRecentEntityNotification(ctx, candidate.UserID, notificationTypeMealPlanRecommended, "meal_plan", candidate.MealPlan.ID, sinceEntity) {
				continue
			}
			server.notifyMealPlanRecommended(ctx, candidate.UserID, candidate.MealPlan)
			notifiedToday[candidate.UserID] = true
		}
	}

	workouts, err := server.store.ListWorkoutRecommendationCandidates(ctx, recommendationBatchLimit)
	if err != nil {
		log.Printf("list workout recommendation candidates failed: %v", err)
	} else {
		for _, candidate := range workouts {
			if notifiedToday[candidate.UserID] || server.hasRecentAnyRecommendationNotification(ctx, candidate.UserID, dayStart) {
				notifiedToday[candidate.UserID] = true
				continue
			}
			if server.hasRecentEntityNotification(ctx, candidate.UserID, notificationTypeWorkoutRecommended, "workout", candidate.Workout.ID, sinceEntity) {
				continue
			}
			server.notifyWorkoutRecommended(ctx, candidate.UserID, candidate.Workout)
			notifiedToday[candidate.UserID] = true
		}
	}
}

func (server *Server) listAllActiveChallenges(ctx context.Context, nowUTC time.Time) ([]db.Challenge, error) {
	const pageSize = int32(200)
	offset := int32(0)
	items := make([]db.Challenge, 0, pageSize)

	for {
		page, err := server.store.ListActiveChallenges(ctx, db.ListActiveChallengesParams{
			NowTs:  nowUTC,
			Offset: offset,
			Limit:  pageSize,
		})
		if err != nil {
			return nil, err
		}
		items = append(items, page...)
		if len(page) < int(pageSize) {
			return items, nil
		}
		offset += pageSize
	}
}

func (server *Server) userHasChallengeCheckinOnDate(ctx context.Context, challengeID, userID int32, date time.Time) bool {
	checkins, err := server.store.ListUserCheckins(ctx, db.ListUserCheckinsParams{
		ChallengeID: challengeID,
		UserID:      userID,
		Offset:      0,
		Limit:       1,
	})
	if err != nil || len(checkins) == 0 {
		return false
	}
	return checkins[0].CheckinDate.Equal(date)
}

func (server *Server) hasRecentChallengeNotification(ctx context.Context, userID int32, notificationType string, challengeID int32, since time.Time) bool {
	items, err := server.store.ListNotifications(ctx, db.ListNotificationsParams{
		UserID:      userID,
		UnreadOnly:  false,
		OffsetCount: 0,
		LimitCount:  100,
	})
	if err != nil {
		return false
	}

	for _, item := range items {
		if item.CreatedAt.Before(since) {
			break
		}
		if item.Type != notificationType {
			continue
		}
		if !item.EntityType.Valid || !strings.EqualFold(item.EntityType.String, "challenge") {
			continue
		}
		if !item.EntityID.Valid || item.EntityID.Int32 != challengeID {
			continue
		}
		return true
	}
	return false
}

func (server *Server) hasRecentSubscriptionNotification(ctx context.Context, userID int32, notificationType string, subscriptionID int32, since time.Time) bool {
	items, err := server.store.ListNotifications(ctx, db.ListNotificationsParams{
		UserID:      userID,
		UnreadOnly:  false,
		LimitCount:  50,
		OffsetCount: 0,
	})
	if err != nil {
		return false
	}

	for _, item := range items {
		if item.Type != notificationType {
			continue
		}
		if !item.EntityType.Valid || item.EntityType.String != "subscription" {
			continue
		}
		if !item.EntityID.Valid || item.EntityID.Int32 != subscriptionID {
			continue
		}
		if item.CreatedAt.Before(since) {
			continue
		}
		return true
	}
	return false
}

func (server *Server) hasRecentEntityNotification(ctx context.Context, userID int32, notificationType string, entityType string, entityID int32, since time.Time) bool {
	items, err := server.store.ListNotifications(ctx, db.ListNotificationsParams{
		UserID:      userID,
		UnreadOnly:  false,
		OffsetCount: 0,
		LimitCount:  100,
	})
	if err != nil {
		return false
	}

	for _, item := range items {
		if item.CreatedAt.Before(since) {
			break
		}
		if item.Type != notificationType {
			continue
		}
		if !item.EntityType.Valid || !strings.EqualFold(item.EntityType.String, entityType) {
			continue
		}
		if !item.EntityID.Valid || item.EntityID.Int32 != entityID {
			continue
		}
		return true
	}
	return false
}

func (server *Server) hasRecentAnyRecommendationNotification(ctx context.Context, userID int32, since time.Time) bool {
	items, err := server.store.ListNotifications(ctx, db.ListNotificationsParams{
		UserID:      userID,
		UnreadOnly:  false,
		OffsetCount: 0,
		LimitCount:  50,
	})
	if err != nil {
		return false
	}

	types := map[string]bool{
		notificationTypeChallengeRecommended: true,
		notificationTypeAIPlanRecommended:    true,
		notificationTypeMealPlanRecommended:  true,
		notificationTypeWorkoutRecommended:   true,
	}

	for _, item := range items {
		if item.CreatedAt.Before(since) {
			break
		}
		if types[item.Type] {
			return true
		}
	}
	return false
}
