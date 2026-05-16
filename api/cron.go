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
		server.runChallengeNotificationJobs()

		// Run every hour
		ticker := time.NewTicker(1 * time.Hour)
		defer ticker.Stop()
		for {
			<-ticker.C
			server.cleanPendingUploads()
			server.runSubscriptionMaintenanceJobs()
			server.runChallengeNotificationJobs()
		}
	}()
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
