package db

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"sync/atomic"
	"testing"
	"time"

	"github.com/lib/pq"
)

var hardeningSeq int64

func requireIntegrationDB(t *testing.T) (*Queries, *sql.DB) {
	t.Helper()
	if testQueries == nil || testDB == nil {
		t.Skip("DB_SOURCE is not set; skipping db/sqlc integration tests")
	}
	return testQueries, testDB
}

func uniqueSuffix(prefix string) string {
	id := atomic.AddInt64(&hardeningSeq, 1)
	return fmt.Sprintf("%s_%d_%d", prefix, time.Now().UnixNano(), id)
}

func createHardeningUser(t *testing.T, q *Queries, prefix string) User {
	t.Helper()
	ctx := context.Background()
	suffix := uniqueSuffix(prefix)
	user, err := q.CreateUser(ctx, CreateUserParams{
		FirstName:    "Test",
		LastName:     suffix,
		Email:        fmt.Sprintf("%s@example.com", suffix),
		PasswordHash: "hash",
		Gender:       "OTHER",
		DateOfBirth:  time.Date(1995, 1, 1, 0, 0, 0, 0, time.UTC),
		HeightCm:     170,
		WeightKg:     70,
		Role:         UserRoleUSER,
		Goals:        []UserGoal{UserGoalGENERALFITNESS},
		ActiveType:   ActiveTypeMODERATELYACTIVE,
	})
	if err != nil {
		t.Fatalf("create user failed: %v", err)
	}
	return user
}

func createHardeningChallenge(t *testing.T, dbConn *sql.DB, slug string) int32 {
	t.Helper()
	ctx := context.Background()
	var id int32
	err := dbConn.QueryRowContext(ctx, `
		INSERT INTO challenges (slug, title, description, kind, visibility, starts_at, ends_at, is_active)
		VALUES ($1, $2, $3, 'WORKOUT_STREAK', 'PUBLIC', $4, $5, TRUE)
		RETURNING id
	`,
		slug,
		"Test Challenge "+slug,
		"Hardening test challenge",
		time.Now().UTC().Add(-24*time.Hour),
		time.Now().UTC().Add(24*time.Hour),
	).Scan(&id)
	if err != nil {
		t.Fatalf("create challenge failed: %v", err)
	}
	return id
}

func setUserLocation(t *testing.T, dbConn *sql.DB, userID int32, lng, lat float64) {
	t.Helper()
	ctx := context.Background()
	_, err := dbConn.ExecContext(ctx, `
		UPDATE users
		SET location = ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography
		WHERE id = $3
	`, lng, lat, userID)
	if err != nil {
		t.Fatalf("set user location failed: %v", err)
	}
}

func createForumAndPostAndComment(t *testing.T, q *Queries, userID int32, prefix string) (Forum, ForumPost, ForumComment) {
	t.Helper()
	ctx := context.Background()
	suffix := uniqueSuffix(prefix)
	forum, err := q.CreateForum(ctx, CreateForumParams{
		Name:        "Forum " + suffix,
		Description: sql.NullString{String: "Hardening forum", Valid: true},
	})
	if err != nil {
		t.Fatalf("create forum failed: %v", err)
	}
	post, err := q.CreatePost(ctx, CreatePostParams{
		ForumID: forum.ID,
		UserID:  userID,
		Title:   "Post " + suffix,
		Content: sql.NullString{String: "Post content", Valid: true},
	})
	if err != nil {
		t.Fatalf("create post failed: %v", err)
	}
	comment, err := q.CreateComment(ctx, CreateCommentParams{
		PostID:  post.ID,
		UserID:  userID,
		Content: "Comment content",
	})
	if err != nil {
		t.Fatalf("create comment failed: %v", err)
	}
	return forum, post, comment
}

func mustUpsertCheckin(t *testing.T, q *Queries, arg UpsertDailyCheckinParams) {
	t.Helper()
	if _, err := q.UpsertDailyCheckin(context.Background(), arg); err != nil {
		t.Fatalf("upsert checkin failed for user %d date %s: %v", arg.UserID, arg.CheckinDate.Format("2006-01-02"), err)
	}
}

func TestChallengeJoinIdempotencyUniqueConstraint(t *testing.T) {
	q, dbConn := requireIntegrationDB(t)
	ctx := context.Background()

	user := createHardeningUser(t, q, "join")
	challengeID := createHardeningChallenge(t, dbConn, "join-"+uniqueSuffix("challenge"))

	_, err := q.CreateParticipant(ctx, CreateParticipantParams{
		ChallengeID: challengeID,
		UserID:      user.ID,
		Status:      sql.NullString{String: "JOINED", Valid: true},
	})
	if err != nil {
		t.Fatalf("initial create participant failed: %v", err)
	}

	_, err = q.CreateParticipant(ctx, CreateParticipantParams{
		ChallengeID: challengeID,
		UserID:      user.ID,
		Status:      sql.NullString{String: "JOINED", Valid: true},
	})
	if err == nil {
		t.Fatalf("expected duplicate participant insert to fail")
	}
	var pqErr *pq.Error
	if !errors.As(err, &pqErr) || pqErr.Code != "23505" {
		t.Fatalf("expected unique violation, got: %v", err)
	}

	count, err := q.CountParticipants(ctx, challengeID)
	if err != nil {
		t.Fatalf("count participants failed: %v", err)
	}
	if count != 1 {
		t.Fatalf("expected participant_count=1, got %d", count)
	}
}

func TestChallengeCheckinUpsertSameDay(t *testing.T) {
	q, dbConn := requireIntegrationDB(t)
	ctx := context.Background()

	user := createHardeningUser(t, q, "checkin")
	challengeID := createHardeningChallenge(t, dbConn, "checkin-"+uniqueSuffix("challenge"))
	_, err := q.CreateParticipant(ctx, CreateParticipantParams{
		ChallengeID: challengeID,
		UserID:      user.ID,
		Status:      sql.NullString{String: "JOINED", Valid: true},
	})
	if err != nil {
		t.Fatalf("create participant failed: %v", err)
	}

	checkinDay := time.Date(2026, 3, 28, 0, 0, 0, 0, time.UTC)
	first, err := q.UpsertDailyCheckin(ctx, UpsertDailyCheckinParams{
		ChallengeID: challengeID,
		UserID:      user.ID,
		CheckinDate: checkinDay,
		Value:       1,
		Note:        sql.NullString{String: "first", Valid: true},
	})
	if err != nil {
		t.Fatalf("first upsert failed: %v", err)
	}
	second, err := q.UpsertDailyCheckin(ctx, UpsertDailyCheckinParams{
		ChallengeID: challengeID,
		UserID:      user.ID,
		CheckinDate: checkinDay,
		Value:       4,
		Note:        sql.NullString{String: "updated", Valid: true},
	})
	if err != nil {
		t.Fatalf("second upsert failed: %v", err)
	}

	if second.ID != first.ID {
		t.Fatalf("expected same checkin row id after upsert, got %d and %d", first.ID, second.ID)
	}
	if !second.CreatedAt.Equal(first.CreatedAt) {
		t.Fatalf("expected created_at unchanged; first=%s second=%s", first.CreatedAt, second.CreatedAt)
	}
	if second.Value != 4 || !second.Note.Valid || second.Note.String != "updated" {
		t.Fatalf("unexpected upserted row values: %+v", second)
	}

	days, err := q.CountUserCheckins(ctx, CountUserCheckinsParams{
		ChallengeID: challengeID,
		UserID:      user.ID,
	})
	if err != nil {
		t.Fatalf("count checkins failed: %v", err)
	}
	if days != 1 {
		t.Fatalf("expected checkin_days=1, got %d", days)
	}
	totalValue, err := q.SumUserCheckinValue(ctx, SumUserCheckinValueParams{
		ChallengeID: challengeID,
		UserID:      user.ID,
	})
	if err != nil {
		t.Fatalf("sum checkin value failed: %v", err)
	}
	if totalValue != 4 {
		t.Fatalf("expected total_value=4, got %d", totalValue)
	}
}

func TestChallengeLeaderboardTieBreakOrder(t *testing.T) {
	q, dbConn := requireIntegrationDB(t)
	ctx := context.Background()

	challengeID := createHardeningChallenge(t, dbConn, "leaderboard-"+uniqueSuffix("challenge"))
	userA := createHardeningUser(t, q, "lb_a")
	userB := createHardeningUser(t, q, "lb_b")
	userC := createHardeningUser(t, q, "lb_c")
	userD := createHardeningUser(t, q, "lb_d")
	users := []User{userA, userB, userC, userD}

	for _, u := range users {
		_, err := q.CreateParticipant(ctx, CreateParticipantParams{
			ChallengeID: challengeID,
			UserID:      u.ID,
			Status:      sql.NullString{String: "JOINED", Valid: true},
		})
		if err != nil {
			t.Fatalf("create participant failed for user %d: %v", u.ID, err)
		}
	}

	base := time.Date(2026, 3, 20, 0, 0, 0, 0, time.UTC)
	mustUpsertCheckin(t, q, UpsertDailyCheckinParams{
		ChallengeID: challengeID, UserID: userA.ID, CheckinDate: base, Value: 2,
	})
	mustUpsertCheckin(t, q, UpsertDailyCheckinParams{
		ChallengeID: challengeID, UserID: userA.ID, CheckinDate: base.AddDate(0, 0, 1), Value: 3,
	})
	mustUpsertCheckin(t, q, UpsertDailyCheckinParams{
		ChallengeID: challengeID, UserID: userB.ID, CheckinDate: base.AddDate(0, 0, -1), Value: 2,
	})
	mustUpsertCheckin(t, q, UpsertDailyCheckinParams{
		ChallengeID: challengeID, UserID: userB.ID, CheckinDate: base, Value: 3,
	})
	mustUpsertCheckin(t, q, UpsertDailyCheckinParams{
		ChallengeID: challengeID, UserID: userC.ID, CheckinDate: base, Value: 1,
	})
	mustUpsertCheckin(t, q, UpsertDailyCheckinParams{
		ChallengeID: challengeID, UserID: userC.ID, CheckinDate: base.AddDate(0, 0, 1), Value: 4,
	})
	mustUpsertCheckin(t, q, UpsertDailyCheckinParams{
		ChallengeID: challengeID, UserID: userD.ID, CheckinDate: base.AddDate(0, 0, 1), Value: 50,
	})

	rows, err := q.LeaderboardByCheckins(ctx, LeaderboardByCheckinsParams{
		ChallengeID: challengeID,
		Offset:      0,
		Limit:       10,
	})
	if err != nil {
		t.Fatalf("leaderboard query failed: %v", err)
	}
	if len(rows) != 4 {
		t.Fatalf("expected 4 leaderboard rows, got %d", len(rows))
	}

	expectedFirst := userA.ID
	expectedSecond := userC.ID
	if userC.ID < userA.ID {
		expectedFirst = userC.ID
		expectedSecond = userA.ID
	}
	expectedOrder := []int32{expectedFirst, expectedSecond, userB.ID, userD.ID}
	for i, wantUserID := range expectedOrder {
		if rows[i].UserID != wantUserID {
			t.Fatalf("unexpected leaderboard order at index %d: got %d want %d", i, rows[i].UserID, wantUserID)
		}
	}

	total, err := q.CountLeaderboardEntries(ctx, challengeID)
	if err != nil {
		t.Fatalf("count leaderboard entries failed: %v", err)
	}
	if total != 4 {
		t.Fatalf("expected leaderboard total=4, got %d", total)
	}
}

func TestForumReactionPutDeleteBehavior(t *testing.T) {
	q, _ := requireIntegrationDB(t)
	ctx := context.Background()

	user := createHardeningUser(t, q, "reaction")
	_, post, comment := createForumAndPostAndComment(t, q, user.ID, "reaction")

	_, err := q.UpsertPostReaction(ctx, UpsertPostReactionParams{
		UserID:   user.ID,
		TargetID: post.ID,
		Reaction: ReactionTypeLIKE,
	})
	if err != nil {
		t.Fatalf("upsert post reaction LIKE failed: %v", err)
	}
	postSummary, err := q.GetPostReactionSummary(ctx, GetPostReactionSummaryParams{
		ID:     post.ID,
		UserID: user.ID,
	})
	if err != nil {
		t.Fatalf("get post reaction summary failed: %v", err)
	}
	if postSummary.LikeCount != 1 || postSummary.DislikeCount != 0 {
		t.Fatalf("unexpected post counts after LIKE: %+v", postSummary)
	}

	_, err = q.UpsertPostReaction(ctx, UpsertPostReactionParams{
		UserID:   user.ID,
		TargetID: post.ID,
		Reaction: ReactionTypeDISLIKE,
	})
	if err != nil {
		t.Fatalf("upsert post reaction DISLIKE failed: %v", err)
	}
	postSummary, err = q.GetPostReactionSummary(ctx, GetPostReactionSummaryParams{
		ID:     post.ID,
		UserID: user.ID,
	})
	if err != nil {
		t.Fatalf("get post reaction summary (after dislike) failed: %v", err)
	}
	if postSummary.LikeCount != 0 || postSummary.DislikeCount != 1 {
		t.Fatalf("unexpected post counts after DISLIKE: %+v", postSummary)
	}

	if err := q.DeletePostReaction(ctx, DeletePostReactionParams{
		UserID:   user.ID,
		TargetID: post.ID,
	}); err != nil {
		t.Fatalf("delete post reaction failed: %v", err)
	}
	if err := q.DeletePostReaction(ctx, DeletePostReactionParams{
		UserID:   user.ID,
		TargetID: post.ID,
	}); err != nil {
		t.Fatalf("second delete post reaction should be idempotent, got: %v", err)
	}
	postSummary, err = q.GetPostReactionSummary(ctx, GetPostReactionSummaryParams{
		ID:     post.ID,
		UserID: user.ID,
	})
	if err != nil {
		t.Fatalf("get post reaction summary (after delete) failed: %v", err)
	}
	if postSummary.LikeCount != 0 || postSummary.DislikeCount != 0 {
		t.Fatalf("unexpected post counts after delete: %+v", postSummary)
	}

	_, err = q.UpsertCommentReaction(ctx, UpsertCommentReactionParams{
		UserID:   user.ID,
		TargetID: comment.ID,
		Reaction: ReactionTypeLIKE,
	})
	if err != nil {
		t.Fatalf("upsert comment reaction LIKE failed: %v", err)
	}
	commentSummary, err := q.GetCommentReactionSummary(ctx, GetCommentReactionSummaryParams{
		ID:     comment.ID,
		UserID: user.ID,
	})
	if err != nil {
		t.Fatalf("get comment reaction summary failed: %v", err)
	}
	if commentSummary.LikeCount != 1 || commentSummary.DislikeCount != 0 {
		t.Fatalf("unexpected comment counts after LIKE: %+v", commentSummary)
	}
	if err := q.DeleteCommentReaction(ctx, DeleteCommentReactionParams{
		UserID:   user.ID,
		TargetID: comment.ID,
	}); err != nil {
		t.Fatalf("delete comment reaction failed: %v", err)
	}
	if err := q.DeleteCommentReaction(ctx, DeleteCommentReactionParams{
		UserID:   user.ID,
		TargetID: comment.ID,
	}); err != nil {
		t.Fatalf("second delete comment reaction should be idempotent, got: %v", err)
	}
	commentSummary, err = q.GetCommentReactionSummary(ctx, GetCommentReactionSummaryParams{
		ID:     comment.ID,
		UserID: user.ID,
	})
	if err != nil {
		t.Fatalf("get comment reaction summary (after delete) failed: %v", err)
	}
	if commentSummary.LikeCount != 0 || commentSummary.DislikeCount != 0 {
		t.Fatalf("unexpected comment counts after delete: %+v", commentSummary)
	}
}

func TestNearbyLocationRequiredPathAndConnectionStatusMapping(t *testing.T) {
	q, dbConn := requireIntegrationDB(t)
	ctx := context.Background()

	anchor := createHardeningUser(t, q, "nearby_anchor")
	withoutLocation := createHardeningUser(t, q, "nearby_no_location")

	_, err := q.GetUserLocation(ctx, withoutLocation.ID)
	if !errors.Is(err, sql.ErrNoRows) {
		t.Fatalf("expected sql.ErrNoRows for user without location, got: %v", err)
	}

	targetNone := createHardeningUser(t, q, "nearby_none")
	targetOutgoing := createHardeningUser(t, q, "nearby_outgoing")
	targetIncoming := createHardeningUser(t, q, "nearby_incoming")
	targetActive := createHardeningUser(t, q, "nearby_active")

	setUserLocation(t, dbConn, anchor.ID, 106.6297, 10.8231)
	setUserLocation(t, dbConn, targetNone.ID, 106.6300, 10.8232)
	setUserLocation(t, dbConn, targetOutgoing.ID, 106.6302, 10.8233)
	setUserLocation(t, dbConn, targetIncoming.ID, 106.6303, 10.8234)
	setUserLocation(t, dbConn, targetActive.ID, 106.6304, 10.8235)

	_, err = q.CreateConnectionRequest(ctx, CreateConnectionRequestParams{
		RequesterID:    anchor.ID,
		TargetID:       targetOutgoing.ID,
		ConnectionType: ConnectionTypeFRIEND,
		Notes:          sql.NullString{},
	})
	if err != nil {
		t.Fatalf("create outgoing request failed: %v", err)
	}
	_, err = q.CreateConnectionRequest(ctx, CreateConnectionRequestParams{
		RequesterID:    targetIncoming.ID,
		TargetID:       anchor.ID,
		ConnectionType: ConnectionTypeFRIEND,
		Notes:          sql.NullString{},
	})
	if err != nil {
		t.Fatalf("create incoming request failed: %v", err)
	}
	_, err = q.CreateConnectionRequest(ctx, CreateConnectionRequestParams{
		RequesterID:    anchor.ID,
		TargetID:       targetActive.ID,
		ConnectionType: ConnectionTypeFRIEND,
		Notes:          sql.NullString{},
	})
	if err != nil {
		t.Fatalf("create active request failed: %v", err)
	}
	_, err = q.UpdateConnectionStatus(ctx, UpdateConnectionStatusParams{
		Status: ConnectionStatusACTIVE,
		User1:  anchor.ID,
		User2:  targetActive.ID,
	})
	if err != nil {
		t.Fatalf("promote active connection failed: %v", err)
	}

	rows, err := q.FindNearbyUsers(ctx, FindNearbyUsersParams{
		Longitude:     106.6297,
		Latitude:      10.8231,
		ExcludeUserID: anchor.ID,
		RadiusMeters:  5000,
		Role:          NullUserRole{},
		OffsetCount:   0,
		LimitCount:    50,
	})
	if err != nil {
		t.Fatalf("find nearby users failed: %v", err)
	}
	statusByUser := map[int32]string{}
	for _, row := range rows {
		statusByUser[row.ID] = row.ConnectionStatus
	}

	if got := statusByUser[targetNone.ID]; got != "NONE" {
		t.Fatalf("expected NONE for targetNone, got %q", got)
	}
	if got := statusByUser[targetOutgoing.ID]; got != "PENDING_OUTGOING" {
		t.Fatalf("expected PENDING_OUTGOING, got %q", got)
	}
	if got := statusByUser[targetIncoming.ID]; got != "PENDING_INCOMING" {
		t.Fatalf("expected PENDING_INCOMING, got %q", got)
	}
	if got := statusByUser[targetActive.ID]; got != "ACTIVE" {
		t.Fatalf("expected ACTIVE, got %q", got)
	}
}

func TestRejectedConnectionReopenAndNearbyResendEligibility(t *testing.T) {
	q, dbConn := requireIntegrationDB(t)
	ctx := context.Background()

	requester := createHardeningUser(t, q, "rejected_reopen_requester")
	target := createHardeningUser(t, q, "rejected_reopen_target")

	setUserLocation(t, dbConn, requester.ID, 106.7317, 10.9123)
	setUserLocation(t, dbConn, target.ID, 106.7320, 10.9124)

	conn, err := q.CreateConnectionRequest(ctx, CreateConnectionRequestParams{
		RequesterID:    requester.ID,
		TargetID:       target.ID,
		ConnectionType: ConnectionTypeFRIEND,
		Notes:          sql.NullString{String: "first try", Valid: true},
	})
	if err != nil {
		t.Fatalf("create connection request failed: %v", err)
	}

	_, err = q.UpdateConnectionStatus(ctx, UpdateConnectionStatusParams{
		Status: ConnectionStatusREJECTED,
		User1:  requester.ID,
		User2:  target.ID,
	})
	if err != nil {
		t.Fatalf("reject connection failed: %v", err)
	}

	rejectedAt := time.Now().UTC().Add(-1 * time.Hour)
	if _, err := dbConn.ExecContext(ctx, `
		UPDATE user_connections
		SET updated_at = $1
		WHERE id = $2
	`, rejectedAt, conn.ID); err != nil {
		t.Fatalf("update rejected timestamp failed: %v", err)
	}

	rows, err := q.FindNearbyUsers(ctx, FindNearbyUsersParams{
		Longitude:                     106.7317,
		Latitude:                      10.9123,
		ExcludeUserID:                 requester.ID,
		RadiusMeters:                  5000,
		Role:                          NullUserRole{},
		RejectedResendCooldownSeconds: int32((24 * time.Hour) / time.Second),
		OffsetCount:                   0,
		LimitCount:                    200,
	})
	if err != nil {
		t.Fatalf("find nearby users during cooldown failed: %v", err)
	}
	var cooldownRow *FindNearbyUsersRow
	for i := range rows {
		if rows[i].ID == target.ID {
			cooldownRow = &rows[i]
			break
		}
	}
	if cooldownRow == nil {
		t.Fatalf("expected target user %d in nearby results during cooldown", target.ID)
	}
	if cooldownRow.ConnectionStatus != "NONE" {
		t.Fatalf("expected rejected connection to surface as NONE, got %q", cooldownRow.ConnectionStatus)
	}
	if cooldownRow.CanSendConnectionRequest {
		t.Fatalf("expected resend to be blocked during cooldown")
	}
	if !cooldownRow.LastRejectedAt.Valid {
		t.Fatalf("expected cooldown timestamp for rejected connection")
	}

	reopened, err := q.ReopenRejectedConnectionRequest(ctx, ReopenRejectedConnectionRequestParams{
		RequesterID:    requester.ID,
		TargetID:       target.ID,
		ConnectionType: ConnectionTypeFRIEND,
		Notes:          sql.NullString{String: "second try", Valid: true},
	})
	if err != nil {
		t.Fatalf("reopen rejected connection failed: %v", err)
	}
	if reopened.Status != ConnectionStatusPENDING {
		t.Fatalf("expected reopened status PENDING, got %s", reopened.Status)
	}
	if reopened.InitiatedBy != requester.ID {
		t.Fatalf("expected reopened initiator %d, got %d", requester.ID, reopened.InitiatedBy)
	}

	_, err = q.UpdateConnectionStatus(ctx, UpdateConnectionStatusParams{
		Status: ConnectionStatusREJECTED,
		User1:  requester.ID,
		User2:  target.ID,
	})
	if err != nil {
		t.Fatalf("reject reopened connection failed: %v", err)
	}

	expiredRejectedAt := time.Now().UTC().Add(-25 * time.Hour)
	if _, err := dbConn.ExecContext(ctx, `
		UPDATE user_connections
		SET updated_at = $1
		WHERE id = $2
	`, expiredRejectedAt, conn.ID); err != nil {
		t.Fatalf("update expired rejected timestamp failed: %v", err)
	}

	rows, err = q.FindNearbyUsers(ctx, FindNearbyUsersParams{
		Longitude:                     106.7317,
		Latitude:                      10.9123,
		ExcludeUserID:                 requester.ID,
		RadiusMeters:                  5000,
		Role:                          NullUserRole{},
		RejectedResendCooldownSeconds: int32((24 * time.Hour) / time.Second),
		OffsetCount:                   0,
		LimitCount:                    200,
	})
	if err != nil {
		t.Fatalf("find nearby users after cooldown failed: %v", err)
	}
	var expiredCooldownRow *FindNearbyUsersRow
	for i := range rows {
		if rows[i].ID == target.ID {
			expiredCooldownRow = &rows[i]
			break
		}
	}
	if expiredCooldownRow == nil {
		t.Fatalf("expected target user %d in nearby results after cooldown", target.ID)
	}
	if !expiredCooldownRow.CanSendConnectionRequest {
		t.Fatalf("expected resend to be allowed after cooldown")
	}
}
