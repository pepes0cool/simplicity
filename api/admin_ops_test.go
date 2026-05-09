package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"reflect"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/gin-gonic/gin/binding"
	"github.com/go-playground/validator/v10"
	"github.com/google/uuid"
	"github.com/johnfercher/maroto/v2"
	"github.com/johnfercher/maroto/v2/pkg/core"
	"github.com/johnfercher/maroto/v2/pkg/props"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/pepes0cool/simplicity/util"
	validator2 "github.com/pepes0cool/simplicity/validator"
	"github.com/stretchr/testify/require"
)

type mockAdminStore struct {
	db.Store
	execTxFn                         func(ctx context.Context, fn func(q db.Querier) error) error
	listUsersFn                      func(ctx context.Context, arg db.ListUsersParams) ([]db.User, error)
	countTotalUsersFn                func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error)
	listActiveUsersFn                func(ctx context.Context, arg db.ListActiveUsersParams) ([]db.User, error)
	countActiveUsersFn               func(ctx context.Context) (int64, error)
	getUserByMailFn                  func(ctx context.Context, email string) (db.User, error)
	createUserFn                     func(ctx context.Context, arg db.CreateUserParams) (db.User, error)
	countNewUsersLastDaysFn          func(ctx context.Context, days string) (int64, error)
	getDAUFn                         func(ctx context.Context) (int64, error)
	getMAUFn                         func(ctx context.Context) (int64, error)
	getRetentionRateFn               func(ctx context.Context, days string) (sql.NullFloat64, error)
	getChurnRateFn                   func(ctx context.Context) (sql.NullFloat64, error)
	getGenderSegFn                   func(ctx context.Context) ([]db.GetGenderSegmentationRow, error)
	getAgeSegFn                      func(ctx context.Context) ([]db.GetAgeSegmentationRow, error)
	getLocSegFn                      func(ctx context.Context) ([]db.GetLocationSegmentationRow, error)
	getGoalSegFn                     func(ctx context.Context) ([]db.GetGoalSegmentationRow, error)
	createFoodFn                     func(ctx context.Context, arg db.CreateFoodParams) (db.Food, error)
	deleteFoodFn                     func(ctx context.Context, id int32) error
	createExerciseTxFn               func(ctx context.Context, arg db.CreateExerciseTxParams) (db.CreateExerciseTxResult, error)
	deleteExerciseFn                 func(ctx context.Context, id string) error
	getFoodFn                        func(ctx context.Context, id int32) (db.Food, error)
	getExerciseImagesByIdFn          func(ctx context.Context, id string) ([]db.GetExerciseImagesByIdRow, error)
	initializeBossFn                 func(ctx context.Context, uuid uuid.UUID) (db.Boss, error)
	finalizeBossFn                   func(ctx context.Context, arg db.FinalizeBossParams) (db.Boss, error)
	deleteBossFn                     func(ctx context.Context, id int32) error
	getBossFn                        func(ctx context.Context, id int32) (db.Boss, error)
	listBossesFn                     func(ctx context.Context, arg db.ListBossesParams) ([]db.Boss, error)
	initializeSoundtrackFn           func(ctx context.Context, uuid uuid.UUID) (db.Soundtrack, error)
	finalizeSoundtrackFn             func(ctx context.Context, arg db.FinalizeSoundtrackParams) (db.Soundtrack, error)
	getSoundtrackFn                  func(ctx context.Context, id int32) (db.Soundtrack, error)
	listSoundtracksFn                func(ctx context.Context, arg db.ListSoundtracksParams) ([]db.Soundtrack, error)
	deleteSoundtrackFn               func(ctx context.Context, id int32) error
	countBossesFn                    func(ctx context.Context) (int64, error)
	countSoundtracksFn               func(ctx context.Context) (int64, error)
	initializeHeroFn                 func(ctx context.Context, uuid uuid.UUID) (db.Hero, error)
	finalizeHeroFn                   func(ctx context.Context, arg db.FinalizeHeroParams) (db.Hero, error)
	listHeroesFn                     func(ctx context.Context, arg db.ListHeroesParams) ([]db.Hero, error)
	countHeroesFn                    func(ctx context.Context) (int64, error)
	getUserConnectionsFn             func(ctx context.Context, arg db.GetUserConnectionsParams) ([]db.GetUserConnectionsRow, error)
	getPendingConnectionRequestsFn   func(ctx context.Context, userID int32) ([]db.GetPendingConnectionRequestsRow, error)
	getUserByIdFn                    func(ctx context.Context, id int32) (db.User, error)
	getConnectionFn                  func(ctx context.Context, arg db.GetConnectionParams) (db.UserConnection, error)
	createConnectionRequestFn        func(ctx context.Context, arg db.CreateConnectionRequestParams) (db.UserConnection, error)
	deletePendingConnectionRequestFn func(ctx context.Context, arg db.DeletePendingConnectionRequestParams) (db.UserConnection, error)
	deleteActiveConnectionFn         func(ctx context.Context, arg db.DeleteActiveConnectionParams) (db.UserConnection, error)
	deletePendingConnectionFn        func(ctx context.Context, arg db.DeletePendingConnectionParams) (db.UserConnection, error)
	updateConnectionStatusFn         func(ctx context.Context, arg db.UpdateConnectionStatusParams) (db.UserConnection, error)
	listExercisesFn                  func(ctx context.Context, arg db.ListExercisesParams) ([]db.ListExercisesRow, error)
	getExerciseInfoFn                func(ctx context.Context, id string) (db.GetExerciseInfoRow, error)
	searchFoodsByNormalizedNameFn    func(ctx context.Context, query string, limit int32) ([]db.Food, error)
	findFoodsByExactNamesFn          func(ctx context.Context, names []string) ([]db.Food, error)
	createForumFn                    func(ctx context.Context, arg db.CreateForumParams) (db.Forum, error)
	listForumFn                      func(ctx context.Context, arg db.ListForumParams) ([]db.Forum, error)
	countForumsFn                    func(ctx context.Context) (int64, error)
	updateForumFn                    func(ctx context.Context, arg db.UpdateForumParams) (db.Forum, error)
	getForumByIdFn                   func(ctx context.Context, id int32) (db.Forum, error)
	deleteForumFn                    func(ctx context.Context, id int32) error
	getPostByIdFn                    func(ctx context.Context, id int32) (db.ForumPost, error)
	getRecentDuplicatePostFn         func(ctx context.Context, arg db.GetRecentDuplicatePostParams) (db.ForumPost, error)
	listImagesByTargetFn             func(ctx context.Context, arg db.ListImagesByTargetParams) ([]db.ListImagesByTargetRow, error)
	createPostTxFn                   func(ctx context.Context, arg db.CreatePostTxParams) (db.CreatePostTxResult, error)
	getRecentDuplicateCommentFn      func(ctx context.Context, arg db.GetRecentDuplicateCommentParams) (db.ForumComment, error)
	createCommentTxFn                func(ctx context.Context, arg db.CreateCommentTxParams) (db.CreateCommentTxResult, error)
	listPostInForumFn                func(ctx context.Context, arg db.ListPostInForumParams) ([]db.ListPostInForumRow, error)
	countPostsInForumFn              func(ctx context.Context, forumID int32) (int64, error)
	listCommentByPostFn              func(ctx context.Context, arg db.ListCommentByPostParams) ([]db.ListCommentByPostRow, error)
	countCommentsByPostFn            func(ctx context.Context, postID int32) (int64, error)
	upsertPostReactionFn             func(ctx context.Context, arg db.UpsertPostReactionParams) (db.Reaction, error)
	getPostReactionSummaryFn         func(ctx context.Context, arg db.GetPostReactionSummaryParams) (db.GetPostReactionSummaryRow, error)
	deletePostReactionFn             func(ctx context.Context, arg db.DeletePostReactionParams) error
	getCommentByIdFn                 func(ctx context.Context, id int32) (db.ForumComment, error)
	upsertCommentReactionFn          func(ctx context.Context, arg db.UpsertCommentReactionParams) (db.Reaction, error)
	getCommentReactionSummaryFn      func(ctx context.Context, arg db.GetCommentReactionSummaryParams) (db.GetCommentReactionSummaryRow, error)
	deleteCommentReactionFn          func(ctx context.Context, arg db.DeleteCommentReactionParams) error
	createNotificationFn             func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error)
	registerDevicePushTokenFn        func(ctx context.Context, arg db.RegisterDevicePushTokenParams) (db.DevicePushToken, error)
	deactivateDevicePushTokenFn      func(ctx context.Context, arg db.DeactivateDevicePushTokenParams) (int64, error)
	listNotificationsFn              func(ctx context.Context, arg db.ListNotificationsParams) ([]db.ListNotificationsRow, error)
	countNotificationsFn             func(ctx context.Context, arg db.CountNotificationsParams) (int64, error)
	countUnreadNotificationsFn       func(ctx context.Context, userID int32) (int64, error)
	getNotificationDetailByIDFn      func(ctx context.Context, id int32) (db.GetNotificationDetailByIDRow, error)
	markNotificationReadFn           func(ctx context.Context, arg db.MarkNotificationReadParams) (db.Notification, error)
	markNotificationsReadFn          func(ctx context.Context, arg db.MarkNotificationsReadParams) (int64, error)
	markAllNotificationsReadFn       func(ctx context.Context, userID int32) (int64, error)
	createHeroSkillFn                func(ctx context.Context, arg db.CreateHeroSkillParams) (db.HeroSkill, error)
	listUserHeroesFn                 func(ctx context.Context, userID int32) ([]db.ListUserHeroesRow, error)
	getHeroFn                        func(ctx context.Context, id int32) (db.Hero, error)
	listHeroSkillsFn                 func(ctx context.Context, heroID int32) ([]db.HeroSkill, error)
	getUserHeroFn                    func(ctx context.Context, arg db.GetUserHeroParams) (db.UserHero, error)
	subtractUserCoinsFn              func(ctx context.Context, arg db.SubtractUserCoinsParams) (int32, error)
	upgradeUserHeroFn                func(ctx context.Context, arg db.UpgradeUserHeroParams) (db.UserHero, error)
	createUserHeroFn                 func(ctx context.Context, arg db.CreateUserHeroParams) (db.UserHero, error)
	updateUserFn                     func(ctx context.Context, arg db.UpdateUserParams) (db.UpdateUserRow, error)
	deleteUserFn                     func(ctx context.Context, id int32) error

	// store operations
	initializeStoreItemFn func(ctx context.Context, argUuid uuid.UUID) (db.StoreItem, error)
	finalizeStoreItemFn   func(ctx context.Context, arg db.FinalizeStoreItemParams) (db.StoreItem, error)
	getStoreItemByUuidFn  func(ctx context.Context, argUuid uuid.UUID) (db.StoreItem, error)
	getStoreItemFn        func(ctx context.Context, id int32) (db.StoreItem, error)
	updateStoreItemFn     func(ctx context.Context, arg db.UpdateStoreItemParams) (db.StoreItem, error)
	deleteStoreItemFn     func(ctx context.Context, argUuid uuid.UUID) error
	listStoreItemsFn      func(ctx context.Context, arg db.ListStoreItemsParams) ([]db.StoreItem, error)
	redeemStoreItemTxFn   func(ctx context.Context, arg db.RedeemStoreItemTxParams) (db.RedeemStoreItemTxResult, error)

	// user location operations
	getUserLocationFn  func(ctx context.Context, userID int32) (db.GetUserLocationRow, error)
	findNearbyUsersFn  func(ctx context.Context, arg db.FindNearbyUsersParams) ([]db.FindNearbyUsersRow, error)
	countNearbyUsersFn func(ctx context.Context, arg db.CountNearbyUsersParams) (int64, error)

	// direct chat operations
	hasActiveConnectionBetweenUsersFn           func(ctx context.Context, arg db.HasActiveConnectionBetweenUsersParams) (bool, error)
	upsertDirectConversationFn                  func(ctx context.Context, arg db.UpsertDirectConversationParams) (db.DirectConversation, error)
	upsertDirectConversationParticipantFn       func(ctx context.Context, arg db.UpsertDirectConversationParticipantParams) error
	getDirectConversationByIDForUserFn          func(ctx context.Context, arg db.GetDirectConversationByIDForUserParams) (db.GetDirectConversationByIDForUserRow, error)
	listDirectConversationsForUserFn            func(ctx context.Context, userID int32) ([]db.ListDirectConversationsForUserRow, error)
	countDirectMessagesForConversationForUserFn func(ctx context.Context, arg db.CountDirectMessagesForConversationForUserParams) (int64, error)
	listDirectMessagesForConversationForUserFn  func(ctx context.Context, arg db.ListDirectMessagesForConversationForUserParams) ([]db.ListDirectMessagesForConversationForUserRow, error)
	createDirectMessageFn                       func(ctx context.Context, arg db.CreateDirectMessageParams) (db.DirectMessage, error)
	touchDirectConversationAfterMessageFn       func(ctx context.Context, arg db.TouchDirectConversationAfterMessageParams) error
	markDirectConversationReadFn                func(ctx context.Context, arg db.MarkDirectConversationReadParams) (db.DirectConversationParticipant, error)
}

type mockCloudStorage struct{}

func (m *mockCloudStorage) GeneratePresignedURL(ctx context.Context, key string, contentType string, expires time.Duration) (string, string, error) {
	return "http://upload.url", "http://public.url", nil
}

type mockMailer struct{}

func (m *mockMailer) SendEmail(subject string, content string, to []string, cc []string, bcc []string, attachFiles []string) error {
	return nil
}

func (m *mockCloudStorage) DeleteFile(ctx context.Context, key string) error {
	return nil
}

func (m *mockCloudStorage) DeleteByPrefix(ctx context.Context, prefix string) error {
	return nil
}

func (m *mockAdminStore) ExecTx(ctx context.Context, fn func(q db.Querier) error) error {
	if m.execTxFn != nil {
		return m.execTxFn(ctx, fn)
	}
	return fn(m)
}

func (m *mockAdminStore) ListUsers(ctx context.Context, arg db.ListUsersParams) ([]db.User, error) {
	if m.listUsersFn != nil {
		return m.listUsersFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) CountTotalUsers(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) {
	if m.countTotalUsersFn != nil {
		return m.countTotalUsersFn(ctx, arg)
	}
	return 0, nil
}
func (m *mockAdminStore) GetDAU(ctx context.Context) (int64, error) {
	if m.getDAUFn != nil {
		return m.getDAUFn(ctx)
	}
	return 0, nil
}
func (m *mockAdminStore) GetMAU(ctx context.Context) (int64, error) {
	if m.getMAUFn != nil {
		return m.getMAUFn(ctx)
	}
	return 0, nil
}
func (m *mockAdminStore) GetRetentionRate(ctx context.Context, days string) (sql.NullFloat64, error) {
	if m.getRetentionRateFn != nil {
		return m.getRetentionRateFn(ctx, days)
	}
	return sql.NullFloat64{}, nil
}
func (m *mockAdminStore) GetChurnRate(ctx context.Context) (sql.NullFloat64, error) {
	if m.getChurnRateFn != nil {
		return m.getChurnRateFn(ctx)
	}
	return sql.NullFloat64{}, nil
}
func (m *mockAdminStore) GetGenderSegmentation(ctx context.Context) ([]db.GetGenderSegmentationRow, error) {
	if m.getGenderSegFn != nil {
		return m.getGenderSegFn(ctx)
	}
	return nil, nil
}
func (m *mockAdminStore) GetAgeSegmentation(ctx context.Context) ([]db.GetAgeSegmentationRow, error) {
	if m.getAgeSegFn != nil {
		return m.getAgeSegFn(ctx)
	}
	return nil, nil
}
func (m *mockAdminStore) GetLocationSegmentation(ctx context.Context) ([]db.GetLocationSegmentationRow, error) {
	if m.getLocSegFn != nil {
		return m.getLocSegFn(ctx)
	}
	return nil, nil
}
func (m *mockAdminStore) GetGoalSegmentation(ctx context.Context) ([]db.GetGoalSegmentationRow, error) {
	if m.getGoalSegFn != nil {
		return m.getGoalSegFn(ctx)
	}
	return nil, nil
}
func (m *mockAdminStore) HasActiveConnectionBetweenUsers(ctx context.Context, arg db.HasActiveConnectionBetweenUsersParams) (bool, error) {
	if m.hasActiveConnectionBetweenUsersFn != nil {
		return m.hasActiveConnectionBetweenUsersFn(ctx, arg)
	}
	return false, nil
}
func (m *mockAdminStore) UpsertDirectConversation(ctx context.Context, arg db.UpsertDirectConversationParams) (db.DirectConversation, error) {
	if m.upsertDirectConversationFn != nil {
		return m.upsertDirectConversationFn(ctx, arg)
	}
	return db.DirectConversation{}, nil
}
func (m *mockAdminStore) UpsertDirectConversationParticipant(ctx context.Context, arg db.UpsertDirectConversationParticipantParams) error {
	if m.upsertDirectConversationParticipantFn != nil {
		return m.upsertDirectConversationParticipantFn(ctx, arg)
	}
	return nil
}
func (m *mockAdminStore) GetDirectConversationByIDForUser(ctx context.Context, arg db.GetDirectConversationByIDForUserParams) (db.GetDirectConversationByIDForUserRow, error) {
	if m.getDirectConversationByIDForUserFn != nil {
		return m.getDirectConversationByIDForUserFn(ctx, arg)
	}
	return db.GetDirectConversationByIDForUserRow{}, nil
}
func (m *mockAdminStore) ListDirectConversationsForUser(ctx context.Context, userID int32) ([]db.ListDirectConversationsForUserRow, error) {
	if m.listDirectConversationsForUserFn != nil {
		return m.listDirectConversationsForUserFn(ctx, userID)
	}
	return nil, nil
}
func (m *mockAdminStore) CountDirectMessagesForConversationForUser(ctx context.Context, arg db.CountDirectMessagesForConversationForUserParams) (int64, error) {
	if m.countDirectMessagesForConversationForUserFn != nil {
		return m.countDirectMessagesForConversationForUserFn(ctx, arg)
	}
	return 0, nil
}
func (m *mockAdminStore) ListDirectMessagesForConversationForUser(ctx context.Context, arg db.ListDirectMessagesForConversationForUserParams) ([]db.ListDirectMessagesForConversationForUserRow, error) {
	if m.listDirectMessagesForConversationForUserFn != nil {
		return m.listDirectMessagesForConversationForUserFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) CreateDirectMessage(ctx context.Context, arg db.CreateDirectMessageParams) (db.DirectMessage, error) {
	if m.createDirectMessageFn != nil {
		return m.createDirectMessageFn(ctx, arg)
	}
	return db.DirectMessage{}, nil
}
func (m *mockAdminStore) TouchDirectConversationAfterMessage(ctx context.Context, arg db.TouchDirectConversationAfterMessageParams) error {
	if m.touchDirectConversationAfterMessageFn != nil {
		return m.touchDirectConversationAfterMessageFn(ctx, arg)
	}
	return nil
}
func (m *mockAdminStore) MarkDirectConversationRead(ctx context.Context, arg db.MarkDirectConversationReadParams) (db.DirectConversationParticipant, error) {
	if m.markDirectConversationReadFn != nil {
		return m.markDirectConversationReadFn(ctx, arg)
	}
	return db.DirectConversationParticipant{}, nil
}
func (m *mockAdminStore) CreateFood(ctx context.Context, arg db.CreateFoodParams) (db.Food, error) {
	if m.createFoodFn != nil {
		return m.createFoodFn(ctx, arg)
	}
	return db.Food{}, nil
}
func (m *mockAdminStore) DeleteFood(ctx context.Context, id int32) error {
	if m.deleteFoodFn != nil {
		return m.deleteFoodFn(ctx, id)
	}
	return nil
}
func (m *mockAdminStore) CreateExerciseTx(ctx context.Context, arg db.CreateExerciseTxParams) (db.CreateExerciseTxResult, error) {
	if m.createExerciseTxFn != nil {
		return m.createExerciseTxFn(ctx, arg)
	}
	return db.CreateExerciseTxResult{}, nil
}
func (m *mockAdminStore) DeleteExercise(ctx context.Context, id string) error {
	if m.deleteExerciseFn != nil {
		return m.deleteExerciseFn(ctx, id)
	}
	return nil
}
func (m *mockAdminStore) GetFood(ctx context.Context, id int32) (db.Food, error) {
	if m.getFoodFn != nil {
		return m.getFoodFn(ctx, id)
	}
	return db.Food{}, nil
}
func (m *mockAdminStore) GetExerciseImagesById(ctx context.Context, id string) ([]db.GetExerciseImagesByIdRow, error) {
	if m.getExerciseImagesByIdFn != nil {
		return m.getExerciseImagesByIdFn(ctx, id)
	}
	return nil, nil
}
func (m *mockAdminStore) ListActiveUsers(ctx context.Context, arg db.ListActiveUsersParams) ([]db.User, error) {
	if m.listActiveUsersFn != nil {
		return m.listActiveUsersFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) CountActiveUsers(ctx context.Context) (int64, error) {
	if m.countActiveUsersFn != nil {
		return m.countActiveUsersFn(ctx)
	}
	return 0, nil
}
func (m *mockAdminStore) GetUserByMail(ctx context.Context, email string) (db.User, error) {
	if m.getUserByMailFn != nil {
		return m.getUserByMailFn(ctx, email)
	}
	return db.User{}, sql.ErrNoRows
}
func (m *mockAdminStore) CreateUser(ctx context.Context, arg db.CreateUserParams) (db.User, error) {
	if m.createUserFn != nil {
		return m.createUserFn(ctx, arg)
	}
	return db.User{}, nil
}
func (m *mockAdminStore) CountNewUsersLastDays(ctx context.Context, days string) (int64, error) {
	if m.countNewUsersLastDaysFn != nil {
		return m.countNewUsersLastDaysFn(ctx, days)
	}
	return 0, nil
}
func (m *mockAdminStore) InitializeBoss(ctx context.Context, uuid uuid.UUID) (db.Boss, error) {
	if m.initializeBossFn != nil {
		return m.initializeBossFn(ctx, uuid)
	}
	return db.Boss{}, nil
}
func (m *mockAdminStore) FinalizeBoss(ctx context.Context, arg db.FinalizeBossParams) (db.Boss, error) {
	if m.finalizeBossFn != nil {
		return m.finalizeBossFn(ctx, arg)
	}
	return db.Boss{}, nil
}
func (m *mockAdminStore) DeleteBoss(ctx context.Context, id int32) error {
	if m.deleteBossFn != nil {
		return m.deleteBossFn(ctx, id)
	}
	return nil
}
func (m *mockAdminStore) GetBoss(ctx context.Context, id int32) (db.Boss, error) {
	if m.getBossFn != nil {
		return m.getBossFn(ctx, id)
	}
	return db.Boss{}, nil
}
func (m *mockAdminStore) ListBosses(ctx context.Context, arg db.ListBossesParams) ([]db.Boss, error) {
	if m.listBossesFn != nil {
		return m.listBossesFn(ctx, arg)
	}
	return nil, nil
}

func (m *mockAdminStore) CountBosses(ctx context.Context) (int64, error) {
	if m.countBossesFn != nil {
		return m.countBossesFn(ctx)
	}
	return 0, nil
}

func (m *mockAdminStore) InitializeSoundtrack(ctx context.Context, uuid uuid.UUID) (db.Soundtrack, error) {
	if m.initializeSoundtrackFn != nil {
		return m.initializeSoundtrackFn(ctx, uuid)
	}
	return db.Soundtrack{}, nil
}

func (m *mockAdminStore) FinalizeSoundtrack(ctx context.Context, arg db.FinalizeSoundtrackParams) (db.Soundtrack, error) {
	if m.finalizeSoundtrackFn != nil {
		return m.finalizeSoundtrackFn(ctx, arg)
	}
	return db.Soundtrack{}, nil
}

func (m *mockAdminStore) GetSoundtrack(ctx context.Context, id int32) (db.Soundtrack, error) {
	if m.getSoundtrackFn != nil {
		return m.getSoundtrackFn(ctx, id)
	}
	return db.Soundtrack{}, nil
}

func (m *mockAdminStore) ListSoundtracks(ctx context.Context, arg db.ListSoundtracksParams) ([]db.Soundtrack, error) {
	if m.listSoundtracksFn != nil {
		return m.listSoundtracksFn(ctx, arg)
	}
	return nil, nil
}

func (m *mockAdminStore) CountSoundtracks(ctx context.Context) (int64, error) {
	if m.countSoundtracksFn != nil {
		return m.countSoundtracksFn(ctx)
	}
	return 0, nil
}

func (m *mockAdminStore) DeleteSoundtrack(ctx context.Context, id int32) error {
	if m.deleteSoundtrackFn != nil {
		return m.deleteSoundtrackFn(ctx, id)
	}
	return nil
}

func (m *mockAdminStore) GetSoundtrackByUuid(ctx context.Context, uuid uuid.UUID) (db.Soundtrack, error) {
	return db.Soundtrack{}, nil
}

func (m *mockAdminStore) UpdateSoundtrack(ctx context.Context, arg db.UpdateSoundtrackParams) (db.Soundtrack, error) {
	return db.Soundtrack{}, nil
}

func (m *mockAdminStore) InitializeHero(ctx context.Context, uuid uuid.UUID) (db.Hero, error) {
	if m.initializeHeroFn != nil {
		return m.initializeHeroFn(ctx, uuid)
	}
	return db.Hero{}, nil
}

func (m *mockAdminStore) FinalizeHero(ctx context.Context, arg db.FinalizeHeroParams) (db.Hero, error) {
	if m.finalizeHeroFn != nil {
		return m.finalizeHeroFn(ctx, arg)
	}
	return db.Hero{}, nil
}

func (m *mockAdminStore) ListHeroes(ctx context.Context, arg db.ListHeroesParams) ([]db.Hero, error) {
	if m.listHeroesFn != nil {
		return m.listHeroesFn(ctx, arg)
	}
	return nil, nil
}

func (m *mockAdminStore) CountHeroes(ctx context.Context) (int64, error) {
	if m.countHeroesFn != nil {
		return m.countHeroesFn(ctx)
	}
	return 0, nil
}

func (m *mockAdminStore) CreateHero(ctx context.Context, arg db.CreateHeroParams) (db.Hero, error) {
	return db.Hero{}, nil
}

func (m *mockAdminStore) GetHero(ctx context.Context, id int32) (db.Hero, error) {
	if m.getHeroFn != nil {
		return m.getHeroFn(ctx, id)
	}
	return db.Hero{}, nil
}

func (m *mockAdminStore) UpdateHero(ctx context.Context, arg db.UpdateHeroParams) (db.Hero, error) {
	return db.Hero{}, nil
}

func (m *mockAdminStore) DeleteHero(ctx context.Context, id int32) error {
	return nil
}

func (m *mockAdminStore) ListPendingHeroes(ctx context.Context) ([]uuid.UUID, error) {
	return nil, nil
}

func (m *mockAdminStore) DeletePendingHeroes(ctx context.Context) error {
	return nil
}

func (m *mockAdminStore) ListPendingBosses(ctx context.Context) ([]uuid.UUID, error) {
	return nil, nil
}

func (m *mockAdminStore) DeletePendingBosses(ctx context.Context) error {
	return nil
}

func (m *mockAdminStore) ListPendingSoundtracks(ctx context.Context) ([]uuid.UUID, error) {
	return nil, nil
}

func (m *mockAdminStore) DeletePendingSoundtracks(ctx context.Context) error {
	return nil
}

func (m *mockAdminStore) AddExerciseImage(ctx context.Context, arg db.AddExerciseImageParams) (db.ExerciseImage, error) {
	return db.ExerciseImage{}, nil
}
func (m *mockAdminStore) AddExerciseInstruction(ctx context.Context, arg db.AddExerciseInstructionParams) (db.ExerciseInstruction, error) {
	return db.ExerciseInstruction{}, nil
}
func (m *mockAdminStore) AddExerciseMuscle(ctx context.Context, arg db.AddExerciseMuscleParams) (db.ExerciseMuscle, error) {
	return db.ExerciseMuscle{}, nil
}
func (m *mockAdminStore) AddImage(ctx context.Context, arg db.AddImageParams) (db.PostCommentImage, error) {
	return db.PostCommentImage{}, nil
}
func (m *mockAdminStore) AddUserChallengePoints(ctx context.Context, arg db.AddUserChallengePointsParams) (int32, error) {
	return 0, nil
}
func (m *mockAdminStore) AddUserCoins(ctx context.Context, arg db.AddUserCoinsParams) (int32, error) {
	return 0, nil
}
func (m *mockAdminStore) AddWorkoutExercise(ctx context.Context, arg db.AddWorkoutExerciseParams) error {
	return nil
}
func (m *mockAdminStore) CheckActiveConnection(ctx context.Context, arg db.CheckActiveConnectionParams) (bool, error) {
	return false, nil
}
func (m *mockAdminStore) CompleteWorkoutSession(ctx context.Context, arg db.CompleteWorkoutSessionParams) (db.WorkoutSession, error) {
	return db.WorkoutSession{}, nil
}
func (m *mockAdminStore) ConsumePlannedLog(ctx context.Context, arg db.ConsumePlannedLogParams) (db.UserNutritionLog, error) {
	return db.UserNutritionLog{}, nil
}
func (m *mockAdminStore) CountActiveChallenges(ctx context.Context, nowTs time.Time) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) CountCommentsByPost(ctx context.Context, postID int32) (int64, error) {
	if m.countCommentsByPostFn != nil {
		return m.countCommentsByPostFn(ctx, postID)
	}
	return 0, nil
}
func (m *mockAdminStore) CountForums(ctx context.Context) (int64, error) {
	if m.countForumsFn != nil {
		return m.countForumsFn(ctx)
	}
	return 0, nil
}
func (m *mockAdminStore) CountLeaderboardEntries(ctx context.Context, challengeID int32) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) CountNearbyUsers(ctx context.Context, arg db.CountNearbyUsersParams) (int64, error) {
	if m.countNearbyUsersFn != nil {
		return m.countNearbyUsersFn(ctx, arg)
	}
	return 0, nil
}
func (m *mockAdminStore) CountNotifications(ctx context.Context, arg db.CountNotificationsParams) (int64, error) {
	if m.countNotificationsFn != nil {
		return m.countNotificationsFn(ctx, arg)
	}
	return 0, nil
}
func (m *mockAdminStore) CountParticipants(ctx context.Context, challengeID int32) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) CountPostsInForum(ctx context.Context, forumID int32) (int64, error) {
	if m.countPostsInForumFn != nil {
		return m.countPostsInForumFn(ctx, forumID)
	}
	return 0, nil
}
func (m *mockAdminStore) CountUnreadNotifications(ctx context.Context, userID int32) (int64, error) {
	if m.countUnreadNotificationsFn != nil {
		return m.countUnreadNotificationsFn(ctx, userID)
	}
	return 0, nil
}
func (m *mockAdminStore) CountUserCheckins(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) CreateChallenge(ctx context.Context, arg db.CreateChallengeParams) (db.Challenge, error) {
	return db.Challenge{}, nil
}
func (m *mockAdminStore) CreateChallengeBoss(ctx context.Context, arg db.CreateChallengeBossParams) error {
	return nil
}
func (m *mockAdminStore) CreateChallengeSoundtrack(ctx context.Context, arg db.CreateChallengeSoundtrackParams) error {
	return nil
}
func (m *mockAdminStore) CreateComment(ctx context.Context, arg db.CreateCommentParams) (db.ForumComment, error) {
	return db.ForumComment{}, nil
}
func (m *mockAdminStore) CreateConnectionRequest(ctx context.Context, arg db.CreateConnectionRequestParams) (db.UserConnection, error) {
	if m.createConnectionRequestFn != nil {
		return m.createConnectionRequestFn(ctx, arg)
	}
	return db.UserConnection{}, nil
}
func (m *mockAdminStore) DeletePendingConnectionRequest(ctx context.Context, arg db.DeletePendingConnectionRequestParams) (db.UserConnection, error) {
	if m.deletePendingConnectionRequestFn != nil {
		return m.deletePendingConnectionRequestFn(ctx, arg)
	}
	return db.UserConnection{}, nil
}
func (m *mockAdminStore) DeleteActiveConnection(ctx context.Context, arg db.DeleteActiveConnectionParams) (db.UserConnection, error) {
	if m.deleteActiveConnectionFn != nil {
		return m.deleteActiveConnectionFn(ctx, arg)
	}
	return db.UserConnection{}, nil
}
func (m *mockAdminStore) CreateExercise(ctx context.Context, arg db.CreateExerciseParams) (db.Exercise, error) {
	return db.Exercise{}, nil
}
func (m *mockAdminStore) CreateForum(ctx context.Context, arg db.CreateForumParams) (db.Forum, error) {
	if m.createForumFn != nil {
		return m.createForumFn(ctx, arg)
	}
	return db.Forum{}, nil
}
func (m *mockAdminStore) CreateHeroSkill(ctx context.Context, arg db.CreateHeroSkillParams) (db.HeroSkill, error) {
	if m.createHeroSkillFn != nil {
		return m.createHeroSkillFn(ctx, arg)
	}
	return db.HeroSkill{}, nil
}
func (m *mockAdminStore) CreateManualNutritionLog(ctx context.Context, arg db.CreateManualNutritionLogParams) (db.UserNutritionLog, error) {
	return db.UserNutritionLog{}, nil
}
func (m *mockAdminStore) CreateMealPlan(ctx context.Context, arg db.CreateMealPlanParams) (db.MealPlan, error) {
	return db.MealPlan{}, nil
}
func (m *mockAdminStore) CreateMealPlanItem(ctx context.Context, arg db.CreateMealPlanItemParams) (db.MealPlanItem, error) {
	return db.MealPlanItem{}, nil
}
func (m *mockAdminStore) CreateNotification(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
	if m.createNotificationFn != nil {
		return m.createNotificationFn(ctx, arg)
	}
	return db.Notification{}, nil
}
func (m *mockAdminStore) RegisterDevicePushToken(ctx context.Context, arg db.RegisterDevicePushTokenParams) (db.DevicePushToken, error) {
	if m.registerDevicePushTokenFn != nil {
		return m.registerDevicePushTokenFn(ctx, arg)
	}
	return db.DevicePushToken{}, nil
}
func (m *mockAdminStore) DeactivateDevicePushToken(ctx context.Context, arg db.DeactivateDevicePushTokenParams) (int64, error) {
	if m.deactivateDevicePushTokenFn != nil {
		return m.deactivateDevicePushTokenFn(ctx, arg)
	}
	return 0, nil
}
func (m *mockAdminStore) ListNotifications(ctx context.Context, arg db.ListNotificationsParams) ([]db.ListNotificationsRow, error) {
	if m.listNotificationsFn != nil {
		return m.listNotificationsFn(ctx, arg)
	}
	return []db.ListNotificationsRow{}, nil
}
func (m *mockAdminStore) CreateNutritionLog(ctx context.Context, arg db.CreateNutritionLogParams) (db.UserNutritionLog, error) {
	return db.UserNutritionLog{}, nil
}
func (m *mockAdminStore) CreateParticipant(ctx context.Context, arg db.CreateParticipantParams) (db.ChallengeParticipant, error) {
	return db.ChallengeParticipant{}, nil
}
func (m *mockAdminStore) CreatePost(ctx context.Context, arg db.CreatePostParams) (db.ForumPost, error) {
	return db.ForumPost{}, nil
}
func (m *mockAdminStore) CreateProApplication(ctx context.Context, arg db.CreateProApplicationParams) (db.ProfessionalApplication, error) {
	return db.ProfessionalApplication{}, nil
}
func (m *mockAdminStore) CreateProfessionalProfile(ctx context.Context, arg db.CreateProfessionalProfileParams) (db.ProfessionalProfile, error) {
	return db.ProfessionalProfile{}, nil
}
func (m *mockAdminStore) CreateSessionExerciseBlueprint(ctx context.Context, arg db.CreateSessionExerciseBlueprintParams) (db.SessionExercisesBlueprint, error) {
	return db.SessionExercisesBlueprint{}, nil
}
func (m *mockAdminStore) CreateStoreItem(ctx context.Context, arg db.CreateStoreItemParams) (db.StoreItem, error) {
	return db.StoreItem{}, nil
}
func (m *mockAdminStore) CreateUserHero(ctx context.Context, arg db.CreateUserHeroParams) (db.UserHero, error) {
	if m.createUserHeroFn != nil {
		return m.createUserHeroFn(ctx, arg)
	}
	return db.UserHero{}, nil
}
func (m *mockAdminStore) CreateUserRedemption(ctx context.Context, arg db.CreateUserRedemptionParams) (db.UserRedemption, error) {
	return db.UserRedemption{}, nil
}
func (m *mockAdminStore) CreateWorkout(ctx context.Context, arg db.CreateWorkoutParams) (db.CreateWorkoutRow, error) {
	return db.CreateWorkoutRow{}, nil
}
func (m *mockAdminStore) CreateWorkoutSession(ctx context.Context, arg db.CreateWorkoutSessionParams) (db.WorkoutSession, error) {
	return db.WorkoutSession{}, nil
}
func (m *mockAdminStore) DecreaseStoreItemStock(ctx context.Context, id int32) (int32, error) {
	return 0, nil
}
func (m *mockAdminStore) DeleteChallengeBoss(ctx context.Context, arg db.DeleteChallengeBossParams) error {
	return nil
}
func (m *mockAdminStore) DeleteChallengeSoundtrack(ctx context.Context, arg db.DeleteChallengeSoundtrackParams) error {
	return nil
}
func (m *mockAdminStore) DeleteCommentReaction(ctx context.Context, arg db.DeleteCommentReactionParams) error {
	if m.deleteCommentReactionFn != nil {
		return m.deleteCommentReactionFn(ctx, arg)
	}
	return nil
}
func (m *mockAdminStore) DeleteForum(ctx context.Context, id int32) error {
	if m.deleteForumFn != nil {
		return m.deleteForumFn(ctx, id)
	}
	return nil
}
func (m *mockAdminStore) DeleteFuturePlannedLogs(ctx context.Context, arg db.DeleteFuturePlannedLogsParams) error {
	return nil
}
func (m *mockAdminStore) DeleteHeroSkill(ctx context.Context, id int32) error { return nil }
func (m *mockAdminStore) DeletePlannedMealPlanLogsInRange(ctx context.Context, arg db.DeletePlannedMealPlanLogsInRangeParams) error {
	return nil
}
func (m *mockAdminStore) DeletePostReaction(ctx context.Context, arg db.DeletePostReactionParams) error {
	if m.deletePostReactionFn != nil {
		return m.deletePostReactionFn(ctx, arg)
	}
	return nil
}
func (m *mockAdminStore) DeleteStoreItem(ctx context.Context, argUuid uuid.UUID) error {
	if m.deleteStoreItemFn != nil {
		return m.deleteStoreItemFn(ctx, argUuid)
	}
	return nil
}
func (m *mockAdminStore) DeleteUser(ctx context.Context, id int32) error {
	if m.deleteUserFn != nil {
		return m.deleteUserFn(ctx, id)
	}
	return nil
}
func (m *mockAdminStore) FindNearbyUsers(ctx context.Context, arg db.FindNearbyUsersParams) ([]db.FindNearbyUsersRow, error) {
	if m.findNearbyUsersFn != nil {
		return m.findNearbyUsersFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) FindNearbyUsersByGoals(ctx context.Context, arg db.FindNearbyUsersByGoalsParams) ([]db.FindNearbyUsersByGoalsRow, error) {
	return nil, nil
}
func (m *mockAdminStore) GetActiveSession(ctx context.Context, userID int32) (db.GetActiveSessionRow, error) {
	return db.GetActiveSessionRow{}, nil
}
func (m *mockAdminStore) GetApplicationByID(ctx context.Context, id int32) (db.ProfessionalApplication, error) {
	return db.ProfessionalApplication{}, nil
}
func (m *mockAdminStore) GetChallengeByID(ctx context.Context, id int32) (db.Challenge, error) {
	return db.Challenge{}, nil
}
func (m *mockAdminStore) GetCommentById(ctx context.Context, id int32) (db.ForumComment, error) {
	if m.getCommentByIdFn != nil {
		return m.getCommentByIdFn(ctx, id)
	}
	return db.ForumComment{}, nil
}
func (m *mockAdminStore) GetCommentReactionSummary(ctx context.Context, arg db.GetCommentReactionSummaryParams) (db.GetCommentReactionSummaryRow, error) {
	if m.getCommentReactionSummaryFn != nil {
		return m.getCommentReactionSummaryFn(ctx, arg)
	}
	return db.GetCommentReactionSummaryRow{}, nil
}
func (m *mockAdminStore) GetConnection(ctx context.Context, arg db.GetConnectionParams) (db.UserConnection, error) {
	if m.getConnectionFn != nil {
		return m.getConnectionFn(ctx, arg)
	}
	return db.UserConnection{}, nil
}
func (m *mockAdminStore) GetDailyNutritionDiary(ctx context.Context, arg db.GetDailyNutritionDiaryParams) ([]db.UserNutritionLog, error) {
	return nil, nil
}
func (m *mockAdminStore) GetExerciseInfo(ctx context.Context, id string) (db.GetExerciseInfoRow, error) {
	if m.getExerciseInfoFn != nil {
		return m.getExerciseInfoFn(ctx, id)
	}
	return db.GetExerciseInfoRow{}, nil
}
func (m *mockAdminStore) GetForumById(ctx context.Context, id int32) (db.Forum, error) {
	if m.getForumByIdFn != nil {
		return m.getForumByIdFn(ctx, id)
	}
	return db.Forum{}, nil
}
func (m *mockAdminStore) GetMealPlan(ctx context.Context, id int32) (db.MealPlan, error) {
	return db.MealPlan{}, nil
}
func (m *mockAdminStore) GetNextSessionStep(ctx context.Context, sessionID int32) (db.GetNextSessionStepRow, error) {
	return db.GetNextSessionStepRow{}, nil
}
func (m *mockAdminStore) GetNotificationByID(ctx context.Context, id int32) (db.Notification, error) {
	return db.Notification{}, nil
}
func (m *mockAdminStore) GetNotificationDetailByID(ctx context.Context, id int32) (db.GetNotificationDetailByIDRow, error) {
	if m.getNotificationDetailByIDFn != nil {
		return m.getNotificationDetailByIDFn(ctx, id)
	}
	return db.GetNotificationDetailByIDRow{}, nil
}
func (m *mockAdminStore) MarkNotificationRead(ctx context.Context, arg db.MarkNotificationReadParams) (db.Notification, error) {
	if m.markNotificationReadFn != nil {
		return m.markNotificationReadFn(ctx, arg)
	}
	return db.Notification{}, nil
}
func (m *mockAdminStore) MarkNotificationsRead(ctx context.Context, arg db.MarkNotificationsReadParams) (int64, error) {
	if m.markNotificationsReadFn != nil {
		return m.markNotificationsReadFn(ctx, arg)
	}
	return 0, nil
}
func (m *mockAdminStore) MarkAllNotificationsRead(ctx context.Context, userID int32) (int64, error) {
	if m.markAllNotificationsReadFn != nil {
		return m.markAllNotificationsReadFn(ctx, userID)
	}
	return 0, nil
}
func (m *mockAdminStore) GetParticipant(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
	return db.ChallengeParticipant{}, nil
}
func (m *mockAdminStore) GetPendingConnectionRequests(ctx context.Context, userID int32) ([]db.GetPendingConnectionRequestsRow, error) {
	if m.getPendingConnectionRequestsFn != nil {
		return m.getPendingConnectionRequestsFn(ctx, userID)
	}
	return nil, nil
}
func (m *mockAdminStore) GetPostById(ctx context.Context, id int32) (db.ForumPost, error) {
	if m.getPostByIdFn != nil {
		return m.getPostByIdFn(ctx, id)
	}
	return db.ForumPost{}, nil
}
func (m *mockAdminStore) GetPostReactionSummary(ctx context.Context, arg db.GetPostReactionSummaryParams) (db.GetPostReactionSummaryRow, error) {
	if m.getPostReactionSummaryFn != nil {
		return m.getPostReactionSummaryFn(ctx, arg)
	}
	return db.GetPostReactionSummaryRow{}, nil
}
func (m *mockAdminStore) GetProApplicationByUserID(ctx context.Context, userID int32) (db.ProfessionalApplication, error) {
	return db.ProfessionalApplication{}, nil
}
func (m *mockAdminStore) GetProProfileByUserID(ctx context.Context, userID int32) (db.ProfessionalProfile, error) {
	return db.ProfessionalProfile{}, nil
}
func (m *mockAdminStore) GetRandomFoods(ctx context.Context, limit int64) ([]db.GetRandomFoodsRow, error) {
	return nil, nil
}
func (m *mockAdminStore) GetRandomHighProteinFoods(ctx context.Context, limit int64) ([]db.GetRandomHighProteinFoodsRow, error) {
	return nil, nil
}
func (m *mockAdminStore) GetRecentDuplicateComment(ctx context.Context, arg db.GetRecentDuplicateCommentParams) (db.ForumComment, error) {
	if m.getRecentDuplicateCommentFn != nil {
		return m.getRecentDuplicateCommentFn(ctx, arg)
	}
	return db.ForumComment{}, sql.ErrNoRows
}
func (m *mockAdminStore) GetRecentDuplicatePost(ctx context.Context, arg db.GetRecentDuplicatePostParams) (db.ForumPost, error) {
	if m.getRecentDuplicatePostFn != nil {
		return m.getRecentDuplicatePostFn(ctx, arg)
	}
	return db.ForumPost{}, sql.ErrNoRows
}
func (m *mockAdminStore) GetSessionSummary(ctx context.Context, arg db.GetSessionSummaryParams) (db.GetSessionSummaryRow, error) {
	return db.GetSessionSummaryRow{}, nil
}
func (m *mockAdminStore) GetStoreItem(ctx context.Context, id int32) (db.StoreItem, error) {
	if m.getStoreItemFn != nil {
		return m.getStoreItemFn(ctx, id)
	}
	return db.StoreItem{}, nil
}
func (m *mockAdminStore) GetUserById(ctx context.Context, id int32) (db.User, error) {
	if m.getUserByIdFn != nil {
		return m.getUserByIdFn(ctx, id)
	}
	return db.User{}, nil
}
func (m *mockAdminStore) GetUserConnections(ctx context.Context, arg db.GetUserConnectionsParams) ([]db.GetUserConnectionsRow, error) {
	if m.getUserConnectionsFn != nil {
		return m.getUserConnectionsFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) GetUserDistance(ctx context.Context, arg db.GetUserDistanceParams) (sql.NullFloat64, error) {
	return sql.NullFloat64{}, nil
}
func (m *mockAdminStore) GetUserHero(ctx context.Context, arg db.GetUserHeroParams) (db.UserHero, error) {
	if m.getUserHeroFn != nil {
		return m.getUserHeroFn(ctx, arg)
	}
	return db.UserHero{}, nil
}
func (m *mockAdminStore) GetUserLocation(ctx context.Context, userID int32) (db.GetUserLocationRow, error) {
	if m.getUserLocationFn != nil {
		return m.getUserLocationFn(ctx, userID)
	}
	return db.GetUserLocationRow{}, nil
}
func (m *mockAdminStore) GetWorkoutDetail(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
	return db.GetWorkoutDetailRow{}, nil
}
func (m *mockAdminStore) GetWorkoutHistory(ctx context.Context, userID int32) ([]db.GetWorkoutHistoryRow, error) {
	return nil, nil
}
func (m *mockAdminStore) GetWorkoutHistoryDetail(ctx context.Context, arg db.GetWorkoutHistoryDetailParams) (db.GetWorkoutHistoryDetailRow, error) {
	return db.GetWorkoutHistoryDetailRow{}, nil
}
func (m *mockAdminStore) GetWorkoutTemplateForSession(ctx context.Context, arg db.GetWorkoutTemplateForSessionParams) ([]db.GetWorkoutTemplateForSessionRow, error) {
	return nil, nil
}
func (m *mockAdminStore) LeaderboardByCheckins(ctx context.Context, arg db.LeaderboardByCheckinsParams) ([]db.LeaderboardByCheckinsRow, error) {
	return nil, nil
}
func (m *mockAdminStore) ListActiveChallenges(ctx context.Context, arg db.ListActiveChallengesParams) ([]db.Challenge, error) {
	return nil, nil
}
func (m *mockAdminStore) ListApplicationsByStatus(ctx context.Context, status db.NullApplicationStatus) ([]db.ProfessionalApplication, error) {
	return nil, nil
}
func (m *mockAdminStore) ListChallengeBosses(ctx context.Context, challengeID int32) ([]db.Boss, error) {
	return nil, nil
}
func (m *mockAdminStore) ListChallengeSoundtracks(ctx context.Context, challengeID int32) ([]db.Soundtrack, error) {
	return nil, nil
}
func (m *mockAdminStore) ListCommentByPost(ctx context.Context, arg db.ListCommentByPostParams) ([]db.ListCommentByPostRow, error) {
	if m.listCommentByPostFn != nil {
		return m.listCommentByPostFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) ListExercises(ctx context.Context, arg db.ListExercisesParams) ([]db.ListExercisesRow, error) {
	if m.listExercisesFn != nil {
		return m.listExercisesFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) ListForum(ctx context.Context, arg db.ListForumParams) ([]db.Forum, error) {
	if m.listForumFn != nil {
		return m.listForumFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) ListHeroSkills(ctx context.Context, heroID int32) ([]db.HeroSkill, error) {
	if m.listHeroSkillsFn != nil {
		return m.listHeroSkillsFn(ctx, heroID)
	}
	return nil, nil
}
func (m *mockAdminStore) ListImagesByTarget(ctx context.Context, arg db.ListImagesByTargetParams) ([]db.ListImagesByTargetRow, error) {
	if m.listImagesByTargetFn != nil {
		return m.listImagesByTargetFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) ListMealPlanItemsWithFood(ctx context.Context, mealPlanID int32) ([]db.ListMealPlanItemsWithFoodRow, error) {
	return nil, nil
}
func (m *mockAdminStore) ListMyMealPlans(ctx context.Context, arg db.ListMyMealPlansParams) ([]db.ListMyMealPlansRow, error) {
	return nil, nil
}
func (m *mockAdminStore) ListMyWorkouts(ctx context.Context, arg db.ListMyWorkoutsParams) ([]db.ListMyWorkoutsRow, error) {
	return nil, nil
}
func (m *mockAdminStore) ListPostInForum(ctx context.Context, arg db.ListPostInForumParams) ([]db.ListPostInForumRow, error) {
	if m.listPostInForumFn != nil {
		return m.listPostInForumFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) DeletePendingConnection(ctx context.Context, arg db.DeletePendingConnectionParams) (db.UserConnection, error) {
	if m.deletePendingConnectionFn != nil {
		return m.deletePendingConnectionFn(ctx, arg)
	}
	return db.UserConnection{}, nil
}
func (m *mockAdminStore) ListPublicMealPlans(ctx context.Context, arg db.ListPublicMealPlansParams) ([]db.ListPublicMealPlansRow, error) {
	return nil, nil
}
func (m *mockAdminStore) ListPublicWorkouts(ctx context.Context, arg db.ListPublicWorkoutsParams) ([]db.ListPublicWorkoutsRow, error) {
	return nil, nil
}
func (m *mockAdminStore) ListStoreItems(ctx context.Context, arg db.ListStoreItemsParams) ([]db.StoreItem, error) {
	if m.listStoreItemsFn != nil {
		return m.listStoreItemsFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) ListUserCheckins(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error) {
	return nil, nil
}
func (m *mockAdminStore) ListUserHeroes(ctx context.Context, userID int32) ([]db.ListUserHeroesRow, error) {
	if m.listUserHeroesFn != nil {
		return m.listUserHeroesFn(ctx, userID)
	}
	return nil, nil
}
func (m *mockAdminStore) ListUserRedemptions(ctx context.Context, arg db.ListUserRedemptionsParams) ([]db.UserRedemption, error) {
	return nil, nil
}
func (m *mockAdminStore) LogWorkoutSet(ctx context.Context, arg db.LogWorkoutSetParams) (db.WorkoutExerciseSessionSet, error) {
	return db.WorkoutExerciseSessionSet{}, nil
}
func (m *mockAdminStore) ReviewApplication(ctx context.Context, arg db.ReviewApplicationParams) (db.ProfessionalApplication, error) {
	return db.ProfessionalApplication{}, nil
}
func (m *mockAdminStore) SubtractUserChallengePoints(ctx context.Context, arg db.SubtractUserChallengePointsParams) (int32, error) {
	return 0, nil
}
func (m *mockAdminStore) SubtractUserCoins(ctx context.Context, arg db.SubtractUserCoinsParams) (int32, error) {
	if m.subtractUserCoinsFn != nil {
		return m.subtractUserCoinsFn(ctx, arg)
	}
	return 0, nil
}
func (m *mockAdminStore) SumUserCheckinValue(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) UpdateBoss(ctx context.Context, arg db.UpdateBossParams) (db.Boss, error) {
	return db.Boss{}, nil
}
func (m *mockAdminStore) UpdateConnectionStatus(ctx context.Context, arg db.UpdateConnectionStatusParams) (db.UserConnection, error) {
	if m.updateConnectionStatusFn != nil {
		return m.updateConnectionStatusFn(ctx, arg)
	}
	return db.UserConnection{}, nil
}
func (m *mockAdminStore) UpdateForum(ctx context.Context, arg db.UpdateForumParams) (db.Forum, error) {
	if m.updateForumFn != nil {
		return m.updateForumFn(ctx, arg)
	}
	return db.Forum{}, nil
}
func (m *mockAdminStore) UpdateMealPlanTotalCalories(ctx context.Context, id sql.NullInt32) (db.MealPlan, error) {
	return db.MealPlan{}, nil
}
func (m *mockAdminStore) UpdateRedemptionStatus(ctx context.Context, arg db.UpdateRedemptionStatusParams) (db.UserRedemption, error) {
	return db.UserRedemption{}, nil
}
func (m *mockAdminStore) UpdateStoreItem(ctx context.Context, arg db.UpdateStoreItemParams) (db.StoreItem, error) {
	if m.updateStoreItemFn != nil {
		return m.updateStoreItemFn(ctx, arg)
	}
	return db.StoreItem{}, nil
}
func (m *mockAdminStore) UpdateUser(ctx context.Context, arg db.UpdateUserParams) (db.UpdateUserRow, error) {
	if m.updateUserFn != nil {
		return m.updateUserFn(ctx, arg)
	}
	return db.UpdateUserRow{}, nil
}
func (m *mockAdminStore) UpdateUserRole(ctx context.Context, arg db.UpdateUserRoleParams) (db.User, error) {
	return db.User{}, nil
}
func (m *mockAdminStore) UpdateWorkoutImage(ctx context.Context, arg db.UpdateWorkoutImageParams) (db.UpdateWorkoutImageRow, error) {
	return db.UpdateWorkoutImageRow{}, nil
}
func (m *mockAdminStore) UpgradeUserHero(ctx context.Context, arg db.UpgradeUserHeroParams) (db.UserHero, error) {
	if m.upgradeUserHeroFn != nil {
		return m.upgradeUserHeroFn(ctx, arg)
	}
	return db.UserHero{}, nil
}
func (m *mockAdminStore) UpsertCommentReaction(ctx context.Context, arg db.UpsertCommentReactionParams) (db.Reaction, error) {
	if m.upsertCommentReactionFn != nil {
		return m.upsertCommentReactionFn(ctx, arg)
	}
	return db.Reaction{}, nil
}
func (m *mockAdminStore) UpsertDailyCheckin(ctx context.Context, arg db.UpsertDailyCheckinParams) (db.ChallengeCheckin, error) {
	return db.ChallengeCheckin{}, nil
}
func (m *mockAdminStore) UpsertPostReaction(ctx context.Context, arg db.UpsertPostReactionParams) (db.Reaction, error) {
	if m.upsertPostReactionFn != nil {
		return m.upsertPostReactionFn(ctx, arg)
	}
	return db.Reaction{}, nil
}
func (m *mockAdminStore) CreatePostTx(ctx context.Context, arg db.CreatePostTxParams) (db.CreatePostTxResult, error) {
	if m.createPostTxFn != nil {
		return m.createPostTxFn(ctx, arg)
	}
	return db.CreatePostTxResult{}, nil
}
func (m *mockAdminStore) CreateCommentTx(ctx context.Context, arg db.CreateCommentTxParams) (db.CreateCommentTxResult, error) {
	if m.createCommentTxFn != nil {
		return m.createCommentTxFn(ctx, arg)
	}
	return db.CreateCommentTxResult{}, nil
}
func (m *mockAdminStore) CreateMealPlanTx(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error) {
	return db.CreateMealPlanTxResult{}, nil
}
func (m *mockAdminStore) ApplyMealPlanTx(ctx context.Context, arg db.ApplyMealPlanTxParams) error {
	return nil
}
func (m *mockAdminStore) CreateWorkoutTx(ctx context.Context, arg db.CreateWorkoutRequest) (db.Workout, error) {
	return db.Workout{}, nil
}
func (m *mockAdminStore) StartWorkoutSessionTx(ctx context.Context, arg db.StartSessionParams) (db.StartSessionResult, error) {
	return db.StartSessionResult{}, nil
}
func (m *mockAdminStore) FindFoodsByExactNames(ctx context.Context, names []string) ([]db.Food, error) {
	if m.findFoodsByExactNamesFn != nil {
		return m.findFoodsByExactNamesFn(ctx, names)
	}
	return nil, nil
}
func (m *mockAdminStore) SearchFoodsByNormalizedName(ctx context.Context, query string, limit int32) ([]db.Food, error) {
	if m.searchFoodsByNormalizedNameFn != nil {
		return m.searchFoodsByNormalizedNameFn(ctx, query, limit)
	}
	return nil, nil
}
func (m *mockAdminStore) InitializeStoreItem(ctx context.Context, argUuid uuid.UUID) (db.StoreItem, error) {
	if m.initializeStoreItemFn != nil {
		return m.initializeStoreItemFn(ctx, argUuid)
	}
	return db.StoreItem{Uuid: argUuid, Name: "PENDING"}, nil
}

func (m *mockAdminStore) FinalizeStoreItem(ctx context.Context, arg db.FinalizeStoreItemParams) (db.StoreItem, error) {
	if m.finalizeStoreItemFn != nil {
		return m.finalizeStoreItemFn(ctx, arg)
	}
	return db.StoreItem{Uuid: arg.Uuid, Name: arg.Name}, nil
}

func (m *mockAdminStore) GetStoreItemByUuid(ctx context.Context, argUuid uuid.UUID) (db.StoreItem, error) {
	if m.getStoreItemByUuidFn != nil {
		return m.getStoreItemByUuidFn(ctx, argUuid)
	}
	return db.StoreItem{Uuid: argUuid}, nil
}

func (m *mockAdminStore) RedeemStoreItemTx(ctx context.Context, arg db.RedeemStoreItemTxParams) (db.RedeemStoreItemTxResult, error) {
	if m.redeemStoreItemTxFn != nil {
		return m.redeemStoreItemTxFn(ctx, arg)
	}
	return db.RedeemStoreItemTxResult{}, nil
}

func newAdminTestRouter(t *testing.T, store db.Store, requestUser *db.User) (*gin.Engine, string) {
	gin.SetMode(gin.TestMode)
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
		Cloud: &CloudOps{
			S3Storage: &mockCloudStorage{},
			redis:     redisTestClient,
		},
		util: &Util{
			config: util.Config{
				AccessTokenDuration:  time.Minute,
				RefreshTokenDuration: time.Hour,
			},
			mailer: &mockMailer{},
		},
	}

	validate, ok := binding.Validator.Engine().(*validator.Validate)
	if ok {
		err := validate.RegisterValidation("email_validation", validator2.ValidateEmail)
		require.NoError(t, err)
	}

	router := gin.New()
	authGroup := router.Group("/", AuthMiddleware(server))
	adminGroup := authGroup.Group("/", RoleMiddleware(db.UserRoleADMIN))
	adminGroup.GET("/api/admin/users", server.AdminListUsers)
	adminGroup.GET("/api/admin/users/active", server.AdminListActiveUsers)
	adminGroup.POST("/api/admin/users", server.AdminCreateUser)
	adminGroup.POST("/api/admin/food", server.AdminCreateFood)
	adminGroup.DELETE("/api/admin/food/:id", server.AdminDeleteFood)
	adminGroup.POST("/api/admin/exercises", server.AdminCreateExercise)
	adminGroup.DELETE("/api/admin/exercises/:id", server.AdminDeleteExercise)
	adminGroup.GET("/api/admin/report/pdf", server.AdminExportReportPDF)
	adminGroup.GET("/api/admin/statistics", server.AdminGetStatistics)
	adminGroup.POST("/api/admin/bosses/setup", server.AdminInitBossUpload)
	adminGroup.POST("/api/admin/bosses", server.AdminFinalizeBoss)
	adminGroup.GET("/api/admin/bosses", server.AdminListBosses)
	adminGroup.DELETE("/api/admin/bosses/:id", server.AdminDeleteBoss)
	adminGroup.POST("/api/admin/soundtracks/setup", server.AdminInitSoundtrackUpload)
	adminGroup.POST("/api/admin/soundtracks", server.AdminFinalizeSoundtrack)
	adminGroup.GET("/api/admin/soundtracks", server.AdminListSoundtracks)
	adminGroup.DELETE("/api/admin/soundtracks/:id", server.AdminDeleteSoundtrack)

	// Added store routes
	adminGroup.POST("/api/admin/store/init", server.AdminInitializeStoreItem)
	adminGroup.POST("/api/admin/store", server.AdminCreateStoreItem)
	adminGroup.PUT("/api/admin/store/:uuid", server.AdminUpdateStoreItem)
	adminGroup.DELETE("/api/admin/store/:uuid", server.AdminDeleteStoreItem)
	adminGroup.POST("/api/admin/store/:uuid/upload", server.AdminInitStoreItemUpload)

	authGroup.GET("/api/store", server.ListStoreItems)
	authGroup.POST("/api/store/redeem", server.RedeemStoreItem)
	authGroup.GET("/api/nearby", server.FindNearbyUsers)

	authGroup.GET("/api/get_upload_url", server.GeneratePresignedURLForUpload)

	// User routes
	router.POST("/api/checkemail", server.CheckEmailAvailability)
	router.POST("/api/login", server.LoginUser)
	router.POST("/api/refresh", server.RefreshToken)
	router.POST("/api/signup/otp", server.RequestOTP)
	router.POST("/api/signup/verify", server.VerifyOTP)

	authGroup.GET("/api/user_info", server.ViewUserInformation)
	authGroup.POST("/api/user/update/:id", server.UpdateUser)
	authGroup.DELETE("/api/user/:id", server.DeleteUser)
	authGroup.POST("/api/logout", server.Logout)

	server.router = router

	var authToken string
	if requestUser != nil {
		payload := token.NewUserPayload(*requestUser)
		authToken, err = maker.CreateToken(payload, time.Minute)
		require.NoError(t, err)
	}

	return router, authToken
}

func ptr[T any](v T) *T {
	return &v
}

func TestServer_AdminListUsers(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					listUsersFn: func(ctx context.Context, arg db.ListUsersParams) ([]db.User, error) {
						return []db.User{{ID: 1, Email: "test@test.com"}}, nil
					},
					countTotalUsersFn: func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) {
						return 1, nil
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodGet, "/api/admin/users?page_id=1&page_size=10", nil)
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminListUsers(tt.args.ctx)
		})
	}
}

func TestServer_AdminListActiveUsers(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					listActiveUsersFn: func(ctx context.Context, arg db.ListActiveUsersParams) ([]db.User, error) {
						return []db.User{{ID: 1, Email: "active@test.com"}}, nil
					},
					countActiveUsersFn: func(ctx context.Context) (int64, error) {
						return 1, nil
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodGet, "/api/admin/users/active?page_id=1&page_size=10", nil)
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminListActiveUsers(tt.args.ctx)
		})
	}
}

func TestServer_AdminCreateUser(t *testing.T) {
	type args struct {
		ctx *gin.Context
		w   *httptest.ResponseRecorder
	}
	tests := []struct {
		name     string
		server   *Server
		args     args
		wantCode int
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					createUserFn: func(ctx context.Context, arg db.CreateUserParams) (db.User, error) {
						return db.User{ID: 1, Email: arg.Email}, nil
					},
				},
			},
			args: func() args {
				w := httptest.NewRecorder()
				ctx, _ := gin.CreateTestContext(w)
				body := map[string]interface{}{
					"first_name":    "John",
					"last_name":     "Doe",
					"email":         "new@test.com",
					"password":      "password123",
					"gender":        "male",
					"date_of_birth": "1995-10-15T00:00:00Z",
					"height_cm":     180.5,
					"weight_kg":     70.0,
					"role":          "USER",
					"goals":         []string{"WEIGHT_LOSS"},
					"active_type":   "VERY_ACTIVE",
				}
				b, _ := json.Marshal(body)
				ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/users", bytes.NewBuffer(b))
				ctx.Request.Header.Set("Content-Type", "application/json")
				return args{ctx: ctx, w: w}
			}(),
			wantCode: http.StatusCreated,
		},
		{
			name: "EmailAlreadyRegistered",
			server: &Server{
				store: &mockAdminStore{
					getUserByMailFn: func(ctx context.Context, email string) (db.User, error) {
						return db.User{ID: 1, Email: email}, nil
					},
				},
			},
			args: func() args {
				w := httptest.NewRecorder()
				ctx, _ := gin.CreateTestContext(w)
				body := map[string]interface{}{
					"first_name":    "John",
					"last_name":     "Doe",
					"email":         "existing@test.com",
					"password":      "password123",
					"gender":        "male",
					"date_of_birth": "1995-10-15T00:00:00Z",
					"height_cm":     180.5,
					"weight_kg":     70.0,
					"role":          "USER",
					"goals":         []string{"WEIGHT_LOSS"},
					"active_type":   "VERY_ACTIVE",
				}
				b, _ := json.Marshal(body)
				ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/users", bytes.NewBuffer(b))
				ctx.Request.Header.Set("Content-Type", "application/json")
				return args{ctx: ctx, w: w}
			}(),
			wantCode: http.StatusConflict,
		},
		{
			name: "DatabaseErrorOnEmailCheck",
			server: &Server{
				store: &mockAdminStore{
					getUserByMailFn: func(ctx context.Context, email string) (db.User, error) {
						return db.User{}, sql.ErrConnDone
					},
				},
			},
			args: func() args {
				w := httptest.NewRecorder()
				ctx, _ := gin.CreateTestContext(w)
				body := map[string]interface{}{
					"first_name":    "John",
					"last_name":     "Doe",
					"email":         "error@test.com",
					"password":      "password123",
					"gender":        "male",
					"date_of_birth": "1995-10-15T00:00:00Z",
					"height_cm":     180.5,
					"weight_kg":     70.0,
					"role":          "USER",
					"goals":         []string{"WEIGHT_LOSS"},
					"active_type":   "VERY_ACTIVE",
				}
				b, _ := json.Marshal(body)
				ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/users", bytes.NewBuffer(b))
				ctx.Request.Header.Set("Content-Type", "application/json")
				return args{ctx: ctx, w: w}
			}(),
			wantCode: http.StatusInternalServerError,
		},
		{
			name: "InvalidActiveType",
			server: &Server{
				store: &mockAdminStore{},
			},
			args: func() args {
				w := httptest.NewRecorder()
				ctx, _ := gin.CreateTestContext(w)
				body := map[string]interface{}{
					"first_name":    "John",
					"last_name":     "Doe",
					"email":         "invalid@test.com",
					"password":      "password123",
					"gender":        "male",
					"date_of_birth": "1995-10-15T00:00:00Z",
					"height_cm":     180.5,
					"weight_kg":     70.0,
					"role":          "USER",
					"goals":         []string{"WEIGHT_LOSS"},
					"active_type":   "INVALID_TYPE",
				}
				b, _ := json.Marshal(body)
				ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/users", bytes.NewBuffer(b))
				ctx.Request.Header.Set("Content-Type", "application/json")
				return args{ctx: ctx, w: w}
			}(),
			wantCode: http.StatusBadRequest,
		},
		{
			name: "InvalidGoals",
			server: &Server{
				store: &mockAdminStore{},
			},
			args: func() args {
				w := httptest.NewRecorder()
				ctx, _ := gin.CreateTestContext(w)
				body := map[string]interface{}{
					"first_name":    "John",
					"last_name":     "Doe",
					"email":         "invalid@test.com",
					"password":      "password123",
					"gender":        "male",
					"date_of_birth": "1995-10-15",
					"height_cm":     180.5,
					"weight_kg":     70.0,
					"role":          "USER",
					"goals":         []string{"INVALID_GOAL"},
					"active_type":   "VERY_ACTIVE",
				}
				b, _ := json.Marshal(body)
				ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/users", bytes.NewBuffer(b))
				ctx.Request.Header.Set("Content-Type", "application/json")
				return args{ctx: ctx, w: w}
			}(),
			wantCode: http.StatusBadRequest,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminCreateUser(tt.args.ctx)
			require.Equal(t, tt.wantCode, tt.args.w.Code)
		})
	}
}

func TestServer_AdminGetStatistics(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					countTotalUsersFn: func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) {
						return 100, nil
					},
					countActiveUsersFn: func(ctx context.Context) (int64, error) {
						return 50, nil
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodGet, "/api/admin/statistics", nil)
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminGetStatistics(tt.args.ctx)
		})
	}
}

func TestServer_AdminCreateFood(t *testing.T) {
	type args struct {
		ctx *gin.Context
		w   *httptest.ResponseRecorder
	}
	tests := []struct {
		name     string
		server   *Server
		args     args
		wantCode int
	}{
		{
			name: "Success",
			server: &Server{
				tokenMaker: func() token.Maker {
					maker, _ := token.NewPasetoMaker("12345678901234567890123456789012")
					return maker
				}(),
				store: &mockAdminStore{
					createFoodFn: func(ctx context.Context, arg db.CreateFoodParams) (db.Food, error) {
						return db.Food{ID: 1, Name: arg.Name}, nil
					},
				},
			},
			args: func() args {
				w := httptest.NewRecorder()
				ctx, _ := gin.CreateTestContext(w)
				body := map[string]interface{}{
					"name":                "Apple",
					"category":            "PACKAGED",
					"ingredients":         []string{"Apple"},
					"portion_description": []string{"1 medium"},
					"calories":            52,
					"protein_g":           0.3,
					"carbs_g":             14,
					"fat_g":               0.2,
				}
				b, _ := json.Marshal(body)
				ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/food", bytes.NewBuffer(b))
				ctx.Request.Header.Set("Content-Type", "application/json")

				// Setup payload for AdminCreateFood
				_, _ = token.NewPasetoMaker("12345678901234567890123456789012")
				user := db.User{ID: 1, Role: db.UserRoleADMIN}
				payload := &token.Payload{
					User: token.NewUserPayload(user),
				}
				ctx.Set(authorizationPayloadKey, payload)

				return args{ctx: ctx, w: w}
			}(),
			wantCode: http.StatusCreated,
		},
		{
			name: "ValidationError",
			server: &Server{
				store: &mockAdminStore{},
			},
			args: func() args {
				w := httptest.NewRecorder()
				ctx, _ := gin.CreateTestContext(w)
				body := map[string]interface{}{
					"name": "", // Name is required
				}
				b, _ := json.Marshal(body)
				ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/food", bytes.NewBuffer(b))
				ctx.Request.Header.Set("Content-Type", "application/json")
				return args{ctx: ctx, w: w}
			}(),
			wantCode: http.StatusBadRequest,
		},
		{
			name: "DatabaseError",
			server: &Server{
				tokenMaker: func() token.Maker {
					maker, _ := token.NewPasetoMaker("12345678901234567890123456789012")
					return maker
				}(),
				store: &mockAdminStore{
					createFoodFn: func(ctx context.Context, arg db.CreateFoodParams) (db.Food, error) {
						return db.Food{}, sql.ErrConnDone
					},
				},
			},
			args: func() args {
				w := httptest.NewRecorder()
				ctx, _ := gin.CreateTestContext(w)
				body := map[string]interface{}{
					"name":                "Apple",
					"category":            "PACKAGED",
					"ingredients":         []string{"Apple"},
					"portion_description": []string{"1 medium"},
					"calories":            52,
					"protein_g":           0.3,
					"carbs_g":             14,
					"fat_g":               0.2,
				}
				b, _ := json.Marshal(body)
				ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/food", bytes.NewBuffer(b))
				ctx.Request.Header.Set("Content-Type", "application/json")

				user := db.User{ID: 1, Role: db.UserRoleADMIN}
				payload := &token.Payload{
					User: token.NewUserPayload(user),
				}
				ctx.Set(authorizationPayloadKey, payload)

				return args{ctx: ctx, w: w}
			}(),
			wantCode: http.StatusInternalServerError,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminCreateFood(tt.args.ctx)
			require.Equal(t, tt.wantCode, tt.args.w.Code)
		})
	}
}

func TestServer_AdminDeleteFood(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					deleteFoodFn: func(ctx context.Context, id int32) error {
						return nil
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Params = []gin.Param{{Key: "id", Value: "1"}}
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminDeleteFood(tt.args.ctx)
		})
	}
}

func TestServer_AdminCreateExercise(t *testing.T) {
	type args struct {
		ctx *gin.Context
		w   *httptest.ResponseRecorder
	}
	tests := []struct {
		name     string
		server   *Server
		args     args
		wantCode int
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					createExerciseTxFn: func(ctx context.Context, arg db.CreateExerciseTxParams) (db.CreateExerciseTxResult, error) {
						return db.CreateExerciseTxResult{
							Exercise: db.Exercise{ID: arg.ID, Name: arg.Name},
						}, nil
					},
				},
			},
			args: func() args {
				w := httptest.NewRecorder()
				ctx, _ := gin.CreateTestContext(w)
				body := map[string]interface{}{
					"id":       "push-up",
					"name":     "Push up",
					"category": "strength",
				}
				b, _ := json.Marshal(body)
				ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/exercises", bytes.NewBuffer(b))
				ctx.Request.Header.Set("Content-Type", "application/json")
				return args{ctx: ctx, w: w}
			}(),
			wantCode: http.StatusCreated,
		},
		{
			name: "ValidationError",
			server: &Server{
				store: &mockAdminStore{},
			},
			args: func() args {
				w := httptest.NewRecorder()
				ctx, _ := gin.CreateTestContext(w)
				body := map[string]interface{}{
					"id": "", // ID is required
				}
				b, _ := json.Marshal(body)
				ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/exercises", bytes.NewBuffer(b))
				ctx.Request.Header.Set("Content-Type", "application/json")
				return args{ctx: ctx, w: w}
			}(),
			wantCode: http.StatusBadRequest,
		},
		{
			name: "DatabaseError",
			server: &Server{
				store: &mockAdminStore{
					createExerciseTxFn: func(ctx context.Context, arg db.CreateExerciseTxParams) (db.CreateExerciseTxResult, error) {
						return db.CreateExerciseTxResult{}, sql.ErrConnDone
					},
				},
			},
			args: func() args {
				w := httptest.NewRecorder()
				ctx, _ := gin.CreateTestContext(w)
				body := map[string]interface{}{
					"id":       "push-up",
					"name":     "Push up",
					"category": "strength",
				}
				b, _ := json.Marshal(body)
				ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/exercises", bytes.NewBuffer(b))
				ctx.Request.Header.Set("Content-Type", "application/json")
				return args{ctx: ctx, w: w}
			}(),
			wantCode: http.StatusInternalServerError,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminCreateExercise(tt.args.ctx)
			require.Equal(t, tt.wantCode, tt.args.w.Code)
		})
	}
}

func TestServer_AdminDeleteExercise(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					deleteExerciseFn: func(ctx context.Context, id string) error {
						return nil
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Params = []gin.Param{{Key: "id", Value: "1"}}
					return ctx
				}(),
			},
		},
		{
			name: "Invalid ID",
			server: &Server{
				store: &mockAdminStore{},
				Cloud: &CloudOps{
					S3Storage: &mockCloudStorage{},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Params = []gin.Param{{Key: "id", Value: "abc"}}
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminDeleteExercise(tt.args.ctx)
		})
	}
}

func TestServer_AdminInitBossUpload(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					initializeBossFn: func(ctx context.Context, u uuid.UUID) (db.Boss, error) {
						return db.Boss{Uuid: u}, nil
					},
				},
				Cloud: &CloudOps{
					S3Storage: &mockCloudStorage{},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/bosses/setup", nil)
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminInitBossUpload(tt.args.ctx)
		})
	}
}

func Test_newBossResponse(t *testing.T) {
	type args struct {
		boss db.Boss
	}
	tests := []struct {
		name string
		args args
		want BossResponse
	}{
		{
			name: "Success",
			args: args{
				boss: db.Boss{
					ID:     1,
					Uuid:   uuid.New(),
					Name:   sql.NullString{String: "Boss 1", Valid: true},
					BaseHp: sql.NullInt32{Int32: 100, Valid: true},
					Status: "ACTIVE",
				},
			},
			want: BossResponse{
				ID:     1,
				Name:   "Boss 1",
				BaseHp: 100,
				Status: "ACTIVE",
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := newBossResponse(tt.args.boss)
			require.Equal(t, tt.want.ID, got.ID)
			require.Equal(t, tt.want.Name, got.Name)
			require.Equal(t, tt.want.BaseHp, got.BaseHp)
			require.Equal(t, tt.want.Status, got.Status)
			require.NotEmpty(t, got.Uuid)
		})
	}
}

func TestServer_AdminFinalizeBoss(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					finalizeBossFn: func(ctx context.Context, arg db.FinalizeBossParams) (db.Boss, error) {
						return db.Boss{Uuid: arg.Uuid, Name: arg.Name, Status: "ACTIVE"}, nil
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					body := AdminFinalizeBossRequest{
						Uuid:        uuid.New().String(),
						Name:        "Finalized Boss",
						IdleUrl:     "http://idle.gif",
						AttackUrl:   "http://atk.gif",
						HurtUrl:     "http://hurt.gif",
						DeathUrl:    "http://death.gif",
						BaseHp:      500,
						BaseDmg:     50,
						AttackSpeed: 2,
					}
					b, _ := json.Marshal(body)
					ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/bosses", bytes.NewBuffer(b))
					ctx.Request.Header.Set("Content-Type", "application/json")
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminFinalizeBoss(tt.args.ctx)
		})
	}
}

func TestServer_AdminListBosses(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					listBossesFn: func(ctx context.Context, arg db.ListBossesParams) ([]db.Boss, error) {
						return []db.Boss{{ID: 1, Name: sql.NullString{String: "Boss 1", Valid: true}}}, nil
					},
					countBossesFn: func(ctx context.Context) (int64, error) {
						return 1, nil
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodGet, "/api/admin/bosses?page_id=1&page_size=10", nil)
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminListBosses(tt.args.ctx)
		})
	}
}

func TestServer_AdminDeleteBoss(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					getBossFn: func(ctx context.Context, id int32) (db.Boss, error) {
						return db.Boss{ID: id, IdleUrl: sql.NullString{String: "http://url.com/idle.gif", Valid: true}}, nil
					},
					deleteBossFn: func(ctx context.Context, id int32) error {
						return nil
					},
				},
				Cloud: &CloudOps{
					S3Storage: &mockCloudStorage{},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Params = []gin.Param{{Key: "id", Value: "1"}}
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminDeleteBoss(tt.args.ctx)
		})
	}
}

func TestServer_AdminExportReportPDF(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					countTotalUsersFn: func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) {
						return 10, nil
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodGet, "/api/admin/report/pdf", nil)
					return ctx
				}(),
			},
		},
		{
			name: "Database Error",
			server: &Server{
				store: &mockAdminStore{
					countTotalUsersFn: func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) {
						return 0, fmt.Errorf("db error")
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodGet, "/api/admin/report/pdf", nil)
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminExportReportPDF(tt.args.ctx)
		})
	}
}

func Test_createRetentionBarChart(t *testing.T) {
	type args struct {
		values []float64
	}
	tests := []struct {
		name string
		args args
		want []byte
	}{
		{
			name: "Success",
			args: args{
				values: []float64{10, 20, 30},
			},
		},
		{
			name: "Empty",
			args: args{
				values: []float64{},
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := createRetentionBarChart(tt.args.values)
			if tt.name == "Empty" {
				require.Empty(t, got)
			} else {
				require.NotEmpty(t, got)
			}
		})
	}
}

func Test_createPieChart(t *testing.T) {
	type args struct {
		title  string
		labels []string
		values []float64
	}
	tests := []struct {
		name string
		args args
		want []byte
	}{
		{
			name: "Success",
			args: args{
				title:  "Test",
				labels: []string{"A", "B"},
				values: []float64{50, 50},
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := createPieChart(tt.args.title, tt.args.labels, tt.args.values)
			require.NotEmpty(t, got)
		})
	}
}

func Test_addSectionHeader(t *testing.T) {
	type args struct {
		m         core.Maroto
		title     string
		bgColor   *props.Color
		textColor *props.Color
	}
	tests := []struct {
		name string
		args args
	}{
		{
			name: "Success",
			args: args{
				m:     maroto.New(),
				title: "Header",
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			addSectionHeader(tt.args.m, tt.args.title, tt.args.bgColor, tt.args.textColor)
		})
	}
}

func Test_kpiComponent(t *testing.T) {
	type args struct {
		title       string
		value       string
		label       string
		accentColor *props.Color
		valColor    *props.Color
		titleColor  *props.Color
	}
	tests := []struct {
		name string
		args args
		want core.Col
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := kpiComponent(tt.args.title, tt.args.value, tt.args.label, tt.args.accentColor, tt.args.valColor, tt.args.titleColor)
			require.NotNil(t, got)
		})
	}
}

func Test_progressBarComponent(t *testing.T) {
	type args struct {
		pct       float64
		fillColor *props.Color
		bgColor   *props.Color
	}
	tests := []struct {
		name string
		args args
		want core.Component
	}{
		{
			name: "Basic",
			args: args{
				pct:       0.75,
				fillColor: &props.Color{Red: 0, Green: 255, Blue: 0},
				bgColor:   &props.Color{Red: 200, Green: 200, Blue: 200},
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := progressBarComponent(tt.args.pct, tt.args.fillColor, tt.args.bgColor)
			require.NotNil(t, got)
		})
	}
}

func Test_segmentChartComponent(t *testing.T) {
	type args struct {
		title      string
		labels     []string
		values     []float64
		barColor   *props.Color
		mutedColor *props.Color
		darkColor  *props.Color
	}
	tests := []struct {
		name string
		args args
		want core.Col
	}{
		{
			name: "Basic",
			args: args{
				title:      "Stats",
				labels:     []string{"A", "B"},
				values:     []float64{10, 20},
				barColor:   &props.Color{Red: 0, Green: 0, Blue: 255},
				mutedColor: &props.Color{Red: 100, Green: 100, Blue: 100},
				darkColor:  &props.Color{Red: 0, Green: 0, Blue: 0},
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := segmentChartComponent(tt.args.title, tt.args.labels, tt.args.values, tt.args.barColor, tt.args.mutedColor, tt.args.darkColor)
			require.NotNil(t, got)
		})
	}
}

func Test_genderSegToLabels(t *testing.T) {
	type args struct {
		seg []db.GetGenderSegmentationRow
	}
	tests := []struct {
		name string
		args args
		want []string
	}{
		{
			name: "Success",
			args: args{
				seg: []db.GetGenderSegmentationRow{
					{Gender: "male", Count: 5},
					{Gender: "female", Count: 10},
				},
			},
			want: []string{"male", "female"},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := genderSegToLabels(tt.args.seg); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("genderSegToLabels() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_genderSegToValues(t *testing.T) {
	type args struct {
		seg []db.GetGenderSegmentationRow
	}
	tests := []struct {
		name string
		args args
		want []float64
	}{
		{
			name: "Success",
			args: args{
				seg: []db.GetGenderSegmentationRow{
					{Gender: "male", Count: 5},
					{Gender: "female", Count: 10},
				},
			},
			want: []float64{5, 10},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := genderSegToValues(tt.args.seg); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("genderSegToValues() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_ageSegToLabels(t *testing.T) {
	type args struct {
		seg []db.GetAgeSegmentationRow
	}
	tests := []struct {
		name string
		args args
		want []string
	}{
		{
			name: "Success",
			args: args{
				seg: []db.GetAgeSegmentationRow{
					{AgeRange: "20-30", Count: 10},
					{AgeRange: "31-40", Count: 20},
				},
			},
			want: []string{"20-30", "31-40"},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := ageSegToLabels(tt.args.seg); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("ageSegToLabels() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_ageSegToValues(t *testing.T) {
	type args struct {
		seg []db.GetAgeSegmentationRow
	}
	tests := []struct {
		name string
		args args
		want []float64
	}{
		{
			name: "Success",
			args: args{
				seg: []db.GetAgeSegmentationRow{
					{AgeRange: "20-30", Count: 10},
					{AgeRange: "31-40", Count: 20},
				},
			},
			want: []float64{10, 20},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := ageSegToValues(tt.args.seg); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("ageSegToValues() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_locSegToLabels(t *testing.T) {
	type args struct {
		seg []db.GetLocationSegmentationRow
	}
	tests := []struct {
		name string
		args args
		want []string
	}{
		{
			name: "Success",
			args: args{
				seg: []db.GetLocationSegmentationRow{
					{Region: "New York", Count: 15},
					{Region: "London", Count: 25},
				},
			},
			want: []string{"New York", "London"},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := locSegToLabels(tt.args.seg); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("locSegToLabels() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_locSegToValues(t *testing.T) {
	type args struct {
		seg []db.GetLocationSegmentationRow
	}
	tests := []struct {
		name string
		args args
		want []float64
	}{
		{
			name: "Success",
			args: args{
				seg: []db.GetLocationSegmentationRow{
					{Region: "New York", Count: 15},
					{Region: "London", Count: 25},
				},
			},
			want: []float64{15, 25},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := locSegToValues(tt.args.seg); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("locSegToValues() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_goalSegToLabels(t *testing.T) {
	type args struct {
		seg []db.GetGoalSegmentationRow
	}
	tests := []struct {
		name string
		args args
		want []string
	}{
		{
			name: "Success",
			args: args{
				seg: []db.GetGoalSegmentationRow{
					{Goal: db.UserGoalWEIGHTLOSS, Count: 10},
					{Goal: db.UserGoalMUSCLEGAIN, Count: 20},
				},
			},
			want: []string{"WEIGHT_LOSS", "MUSCLE_GAIN"},
		},
		{
			name: "Empty",
			args: args{
				seg: []db.GetGoalSegmentationRow{},
			},
			want: []string{},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := goalSegToLabels(tt.args.seg); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("goalSegToLabels() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_goalSegToValues(t *testing.T) {
	type args struct {
		seg []db.GetGoalSegmentationRow
	}
	tests := []struct {
		name string
		args args
		want []float64
	}{
		{
			name: "Success",
			args: args{
				seg: []db.GetGoalSegmentationRow{
					{Goal: db.UserGoalWEIGHTLOSS, Count: 10},
					{Goal: db.UserGoalMUSCLEGAIN, Count: 20},
				},
			},
			want: []float64{10, 20},
		},
		{
			name: "Empty",
			args: args{
				seg: []db.GetGoalSegmentationRow{},
			},
			want: []float64{},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := goalSegToValues(tt.args.seg); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("goalSegToValues() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_AdminInitSoundtrackUpload(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					initializeSoundtrackFn: func(ctx context.Context, uuid uuid.UUID) (db.Soundtrack, error) {
						return db.Soundtrack{Uuid: uuid}, nil
					},
				},
				Cloud: &CloudOps{
					S3Storage: &mockCloudStorage{},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/soundtracks/setup?file_type=audio/mpeg", nil)
					return ctx
				}(),
			},
		},
		{
			name: "Unsupported Media Type",
			server: &Server{
				store: &mockAdminStore{},
				Cloud: &CloudOps{
					S3Storage: &mockCloudStorage{},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/soundtracks/setup?file_type=video/mp4", nil)
					return ctx
				}(),
			},
		},
		{
			name: "Database Error",
			server: &Server{
				store: &mockAdminStore{
					initializeSoundtrackFn: func(ctx context.Context, uuid uuid.UUID) (db.Soundtrack, error) {
						return db.Soundtrack{}, fmt.Errorf("db error")
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/soundtracks/setup?file_type=audio/mpeg", nil)
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminInitSoundtrackUpload(tt.args.ctx)
		})
	}
}

func Test_newSoundtrackResponse(t *testing.T) {
	type args struct {
		st db.Soundtrack
	}
	tests := []struct {
		name string
		args args
		want SoundtrackResponse
	}{
		{
			name: "Success",
			args: args{
				st: db.Soundtrack{
					ID:        1,
					Uuid:      uuid.New(),
					Name:      sql.NullString{String: "Test Song", Valid: true},
					Url:       sql.NullString{String: "http://test.com/song.mp3", Valid: true},
					Format:    sql.NullString{String: "audio/mpeg", Valid: true},
					Duration:  sql.NullInt32{Int32: 180, Valid: true},
					Status:    "ACTIVE",
					CreatedAt: time.Now(),
				},
			},
			want: SoundtrackResponse{
				ID:       1,
				Name:     "Test Song",
				Url:      "http://test.com/song.mp3",
				Format:   "audio/mpeg",
				Duration: 180,
				Status:   "ACTIVE",
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := newSoundtrackResponse(tt.args.st)
			require.Equal(t, tt.want.ID, got.ID)
			require.Equal(t, tt.want.Name, got.Name)
			require.Equal(t, tt.want.Url, got.Url)
			require.Equal(t, tt.want.Format, got.Format)
			require.Equal(t, tt.want.Duration, got.Duration)
			require.Equal(t, tt.want.Status, got.Status)
			require.NotEmpty(t, got.Uuid)
		})
	}
}

func TestServer_AdminFinalizeSoundtrack(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					finalizeSoundtrackFn: func(ctx context.Context, arg db.FinalizeSoundtrackParams) (db.Soundtrack, error) {
						return db.Soundtrack{
							ID:       1,
							Uuid:     arg.Uuid,
							Name:     arg.Name,
							Url:      arg.Url,
							Format:   arg.Format,
							Duration: arg.Duration,
							Status:   "ACTIVE",
						}, nil
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					stUuid := uuid.New().String()
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					body := AdminFinalizeSoundtrackRequest{
						Uuid:     stUuid,
						Name:     "Finalized Song",
						Url:      "http://cdn.com/song.mp3",
						Format:   "audio/mpeg",
						Duration: 200,
					}
					b, _ := json.Marshal(body)
					ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/soundtracks", bytes.NewBuffer(b))
					ctx.Request.Header.Set("Content-Type", "application/json")
					return ctx
				}(),
			},
		},
		{
			name: "Invalid UUID",
			server: &Server{
				store: &mockAdminStore{},
				Cloud: &CloudOps{
					S3Storage: &mockCloudStorage{},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					body := map[string]interface{}{
						"uuid":     "invalid-uuid",
						"name":     "Song",
						"url":      "http://url.com",
						"format":   "audio/mpeg",
						"duration": 100,
					}
					b, _ := json.Marshal(body)
					ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/soundtracks", bytes.NewBuffer(b))
					ctx.Request.Header.Set("Content-Type", "application/json")
					return ctx
				}(),
			},
		},
		{
			name: "Not Found",
			server: &Server{
				store: &mockAdminStore{
					finalizeSoundtrackFn: func(ctx context.Context, arg db.FinalizeSoundtrackParams) (db.Soundtrack, error) {
						return db.Soundtrack{}, sql.ErrNoRows
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					body := AdminFinalizeSoundtrackRequest{
						Uuid:     uuid.New().String(),
						Name:     "Song",
						Url:      "http://url.com",
						Format:   "audio/mpeg",
						Duration: 100,
					}
					b, _ := json.Marshal(body)
					ctx.Request = httptest.NewRequest(http.MethodPost, "/api/admin/soundtracks", bytes.NewBuffer(b))
					ctx.Request.Header.Set("Content-Type", "application/json")
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminFinalizeSoundtrack(tt.args.ctx)
		})
	}
}

func TestServer_AdminListSoundtracks(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					listSoundtracksFn: func(ctx context.Context, arg db.ListSoundtracksParams) ([]db.Soundtrack, error) {
						return []db.Soundtrack{
							{ID: 1, Name: sql.NullString{String: "Song 1", Valid: true}},
						}, nil
					},
					countSoundtracksFn: func(ctx context.Context) (int64, error) {
						return 1, nil
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodGet, "/api/admin/soundtracks?page_id=1&page_size=10", nil)
					return ctx
				}(),
			},
		},
		{
			name: "Database Error",
			server: &Server{
				store: &mockAdminStore{
					listSoundtracksFn: func(ctx context.Context, arg db.ListSoundtracksParams) ([]db.Soundtrack, error) {
						return nil, fmt.Errorf("db error")
					},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodGet, "/api/admin/soundtracks?page_id=1&page_size=10", nil)
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminListSoundtracks(tt.args.ctx)
		})
	}
}

func TestServer_AdminDeleteSoundtrack(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		{
			name: "Success",
			server: &Server{
				store: &mockAdminStore{
					getSoundtrackFn: func(ctx context.Context, id int32) (db.Soundtrack, error) {
						return db.Soundtrack{ID: id, Url: sql.NullString{String: "http://url.com/file.mp3", Valid: true}}, nil
					},
					deleteSoundtrackFn: func(ctx context.Context, id int32) error {
						return nil
					},
				},
				Cloud: &CloudOps{
					S3Storage: &mockCloudStorage{},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Params = []gin.Param{{Key: "id", Value: "1"}}
					return ctx
				}(),
			},
		},
		{
			name: "Invalid ID",
			server: &Server{
				store: &mockAdminStore{},
				Cloud: &CloudOps{
					S3Storage: &mockCloudStorage{},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Params = []gin.Param{{Key: "id", Value: "abc"}}
					return ctx
				}(),
			},
		},
		{
			name: "Delete Error",
			server: &Server{
				store: &mockAdminStore{
					getSoundtrackFn: func(ctx context.Context, id int32) (db.Soundtrack, error) {
						return db.Soundtrack{ID: id}, nil
					},
					deleteSoundtrackFn: func(ctx context.Context, id int32) error {
						return fmt.Errorf("delete error")
					},
				},
				Cloud: &CloudOps{
					S3Storage: &mockCloudStorage{},
				},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Params = []gin.Param{{Key: "id", Value: "1"}}
					return ctx
				}(),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AdminDeleteSoundtrack(tt.args.ctx)
		})
	}
}
