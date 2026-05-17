package api

import (
	"context"
	"database/sql"
	"fmt"
	"testing"
	"time"

	"github.com/google/uuid"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

type mockCronStore struct {
	db.Store
	pendingHeroes             []uuid.UUID
	pendingBosses             []uuid.UUID
	pendingSoundtracks        []uuid.UUID
	endingSoonSubs            []db.ListSubscriptionsEndingBetweenRow
	expiredSubs               []db.Subscription
	expiredPendingRows        []db.ListExpiredPendingCheckoutsRow
	updatedPaymentIDs         []int32
	updatedSubStatusIDs       []int32
	canceledVoucherPaymentIDs []int32
	createdNotifications      []db.CreateNotificationParams
	deletedHeroes             bool
	deletedBosses             bool
	deletedSoundtracks        bool
	expireCalledAt            *time.Time
	expiredPendingAt          *time.Time
	listNotificationsFn       func(ctx context.Context, arg db.ListNotificationsParams) ([]db.ListNotificationsRow, error)
	listUserCheckinsFn        func(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error)
}

func (m *mockCronStore) ListPendingHeroes(ctx context.Context) ([]uuid.UUID, error) {
	return m.pendingHeroes, nil
}
func (m *mockCronStore) DeletePendingHeroes(ctx context.Context) error {
	m.deletedHeroes = true
	return nil
}
func (m *mockCronStore) ListPendingBosses(ctx context.Context) ([]uuid.UUID, error) {
	return m.pendingBosses, nil
}
func (m *mockCronStore) DeletePendingBosses(ctx context.Context) error {
	m.deletedBosses = true
	return nil
}
func (m *mockCronStore) ListPendingSoundtracks(ctx context.Context) ([]uuid.UUID, error) {
	return m.pendingSoundtracks, nil
}
func (m *mockCronStore) DeletePendingSoundtracks(ctx context.Context) error {
	m.deletedSoundtracks = true
	return nil
}
func (m *mockCronStore) ListNotifications(ctx context.Context, arg db.ListNotificationsParams) ([]db.ListNotificationsRow, error) {
	if m.listNotificationsFn != nil {
		return m.listNotificationsFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockCronStore) ListUserCheckins(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error) {
	if m.listUserCheckinsFn != nil {
		return m.listUserCheckinsFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockCronStore) ListSubscriptionsEndingBetween(ctx context.Context, arg db.ListSubscriptionsEndingBetweenParams) ([]db.ListSubscriptionsEndingBetweenRow, error) {
	return m.endingSoonSubs, nil
}
func (m *mockCronStore) ExpireActiveSubscriptionsDueBefore(ctx context.Context, now sql.NullTime) ([]db.Subscription, error) {
	if now.Valid {
		m.expireCalledAt = &now.Time
	}
	return m.expiredSubs, nil
}
func (m *mockCronStore) ListExpiredPendingCheckouts(ctx context.Context, cutoff sql.NullTime) ([]db.ListExpiredPendingCheckoutsRow, error) {
	if cutoff.Valid {
		m.expiredPendingAt = &cutoff.Time
	}
	return m.expiredPendingRows, nil
}
func (m *mockCronStore) ExecTx(ctx context.Context, fn func(db.Querier) error) error {
	return fn(m)
}
func (m *mockCronStore) UpdatePayment(ctx context.Context, arg db.UpdatePaymentParams) (db.Payment, error) {
	m.updatedPaymentIDs = append(m.updatedPaymentIDs, arg.ID)
	return db.Payment{ID: arg.ID, Status: arg.Status.PaymentStatus}, nil
}
func (m *mockCronStore) CancelVoucherRedemptionsByPaymentID(ctx context.Context, paymentID sql.NullInt32) ([]db.VoucherRedemption, error) {
	if paymentID.Valid {
		m.canceledVoucherPaymentIDs = append(m.canceledVoucherPaymentIDs, paymentID.Int32)
	}
	return nil, nil
}
func (m *mockCronStore) UpdateSubscription(ctx context.Context, arg db.UpdateSubscriptionParams) (db.Subscription, error) {
	m.updatedSubStatusIDs = append(m.updatedSubStatusIDs, arg.ID)
	return db.Subscription{ID: arg.ID, Status: arg.Status.SubscriptionStatus}, nil
}
func (m *mockCronStore) GetPlan(ctx context.Context, id int32) (db.Plan, error) {
	return db.Plan{ID: id, Name: "Plus Monthly", BillingCycle: "MONTHLY"}, nil
}
func (m *mockCronStore) CreateNotification(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
	m.createdNotifications = append(m.createdNotifications, arg)
	return db.Notification{ID: int32(len(m.createdNotifications)), UserID: arg.UserID, Type: arg.Type}, nil
}

type mockCronCloud struct {
	mockCloudStorage
	deletedPrefixes []string
}

func (m *mockCronCloud) DeleteByPrefix(ctx context.Context, prefix string) error {
	m.deletedPrefixes = append(m.deletedPrefixes, prefix)
	return nil
}

func TestServer_startCronJobs(t *testing.T) {
	server := &Server{}
	// This just starts a goroutine, hard to test without blocking or fake ticker.
	// We just ensure it doesn't panic.
	require.NotPanics(t, func() {
		server.startCronJobs()
	})
}

func TestServer_cleanPendingUploads(t *testing.T) {
	heroUuid := uuid.New()
	bossUuid := uuid.New()
	soundtrackUuid := uuid.New()

	store := &mockCronStore{
		pendingHeroes:      []uuid.UUID{heroUuid},
		pendingBosses:      []uuid.UUID{bossUuid},
		pendingSoundtracks: []uuid.UUID{soundtrackUuid},
	}
	cloud := &mockCronCloud{}
	server := &Server{
		store: store,
		Cloud: &CloudOps{
			S3Storage: cloud,
		},
	}

	server.cleanPendingUploads()

	require.True(t, store.deletedHeroes)
	require.True(t, store.deletedBosses)
	require.True(t, store.deletedSoundtracks)

	expectedPrefixes := []string{
		fmt.Sprintf("static/bosses/%s/", bossUuid.String()),
		fmt.Sprintf("static/soundtracks/%s/", soundtrackUuid.String()),
		fmt.Sprintf("static/heroes/%s/", heroUuid.String()),
	}

	require.ElementsMatch(t, expectedPrefixes, cloud.deletedPrefixes)
}

func TestServer_hasRecentChallengeNotification(t *testing.T) {
	now := time.Date(2026, 5, 10, 20, 0, 0, 0, time.UTC)
	store := &mockCronStore{
		listNotificationsFn: func(ctx context.Context, arg db.ListNotificationsParams) ([]db.ListNotificationsRow, error) {
			require.Equal(t, int32(7), arg.UserID)
			return []db.ListNotificationsRow{
				{
					Type:       notificationTypeChallengeMissedToday,
					EntityType: sql.NullString{String: "challenge", Valid: true},
					EntityID:   sql.NullInt32{Int32: 55, Valid: true},
					CreatedAt:  now.Add(-2 * time.Hour),
				},
			}, nil
		},
	}

	server := &Server{store: store}
	found := server.hasRecentChallengeNotification(
		context.Background(),
		7,
		notificationTypeChallengeMissedToday,
		55,
		now.Add(-12*time.Hour),
	)
	require.True(t, found)
}

func TestServer_userHasChallengeCheckinOnDate(t *testing.T) {
	checkinDate := time.Date(2026, 5, 10, 0, 0, 0, 0, time.UTC)
	store := &mockCronStore{
		listUserCheckinsFn: func(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error) {
			require.Equal(t, int32(12), arg.ChallengeID)
			require.Equal(t, int32(9), arg.UserID)
			return []db.ChallengeCheckin{
				{ChallengeID: 12, UserID: 9, CheckinDate: checkinDate},
			}, nil
		},
	}

	server := &Server{store: store}
	hasCheckin := server.userHasChallengeCheckinOnDate(
		context.Background(),
		12,
		9,
		checkinDate,
	)
	require.True(t, hasCheckin)
}

func TestServer_runSubscriptionMaintenanceJobs(t *testing.T) {
	pending := db.ListExpiredPendingCheckoutsRow{
		SubscriptionID: 11,
		PaymentID:      29,
		PaymentMethod:  "VNPAY",
		PaymentStatus:  db.PaymentStatusPENDING,
	}
	now := time.Now().UTC()
	store := &mockCronStore{
		endingSoonSubs: []db.ListSubscriptionsEndingBetweenRow{
			{
				ID:           7,
				UserID:       42,
				PlanID:       3,
				Status:       db.SubscriptionStatusACTIVE,
				AutoRenew:    true,
				EndDate:      sql.NullTime{Time: now.Add(48 * time.Hour), Valid: true},
				PlanName:     "Plus Monthly",
				BillingCycle: "MONTHLY",
			},
		},
		expiredSubs: []db.Subscription{{ID: 5, UserID: 43, PlanID: 4, Status: db.SubscriptionStatusEXPIRED}},
		expiredPendingRows: []db.ListExpiredPendingCheckoutsRow{
			pending,
		},
	}
	server := &Server{store: store}

	server.runSubscriptionMaintenanceJobs()

	require.NotNil(t, store.expireCalledAt)
	require.NotNil(t, store.expiredPendingAt)
	require.Equal(t, []int32{pending.PaymentID}, store.updatedPaymentIDs)
	require.Equal(t, []int32{pending.SubscriptionID}, store.updatedSubStatusIDs)
	require.Len(t, store.createdNotifications, 2)
	require.Equal(t, notificationTypeSubscriptionRenewalDue, store.createdNotifications[0].Type)
	require.Equal(t, notificationTypeSubscriptionExpired, store.createdNotifications[1].Type)
}
