package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/gin-gonic/gin/binding"
	"github.com/go-playground/validator/v10"
	"github.com/google/uuid"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/pepes0cool/simplicity/util"
	validator2 "github.com/pepes0cool/simplicity/validator"
	"github.com/stretchr/testify/require"
)

type mockAdminStore struct {
	db.Store
	listUsersFn             func(ctx context.Context, arg db.ListUsersParams) ([]db.User, error)
	countTotalUsersFn       func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error)
	listActiveUsersFn       func(ctx context.Context, arg db.ListActiveUsersParams) ([]db.User, error)
	countActiveUsersFn      func(ctx context.Context) (int64, error)
	getUserByMailFn         func(ctx context.Context, email string) (db.User, error)
	createUserFn            func(ctx context.Context, arg db.CreateUserParams) (db.User, error)
	countNewUsersLastDaysFn func(ctx context.Context, days string) (int64, error)
	getDAUFn                func(ctx context.Context) (int64, error)
	getMAUFn                func(ctx context.Context) (int64, error)
	getRetentionRateFn      func(ctx context.Context, days string) (sql.NullFloat64, error)
	getChurnRateFn          func(ctx context.Context) (sql.NullFloat64, error)
	getGenderSegFn          func(ctx context.Context) ([]db.GetGenderSegmentationRow, error)
	getAgeSegFn             func(ctx context.Context) ([]db.GetAgeSegmentationRow, error)
	getLocSegFn             func(ctx context.Context) ([]db.GetLocationSegmentationRow, error)
	getGoalSegFn            func(ctx context.Context) ([]db.GetGoalSegmentationRow, error)
	createFoodFn            func(ctx context.Context, arg db.CreateFoodParams) (db.Food, error)
	deleteFoodFn            func(ctx context.Context, id int32) error
	createExerciseTxFn      func(ctx context.Context, arg db.CreateExerciseTxParams) (db.CreateExerciseTxResult, error)
	deleteExerciseFn        func(ctx context.Context, id string) error
	getFoodFn               func(ctx context.Context, id int32) (db.Food, error)
	getExerciseImagesByIdFn func(ctx context.Context, id string) ([]db.GetExerciseImagesByIdRow, error)
	initializeBossFn        func(ctx context.Context, uuid uuid.UUID) (db.Boss, error)
	finalizeBossFn          func(ctx context.Context, arg db.FinalizeBossParams) (db.Boss, error)
	deleteBossFn            func(ctx context.Context, id int32) error
	getBossFn               func(ctx context.Context, id int32) (db.Boss, error)
	listBossesFn            func(ctx context.Context, arg db.ListBossesParams) ([]db.Boss, error)
	initializeSoundtrackFn  func(ctx context.Context, uuid uuid.UUID) (db.Soundtrack, error)
	finalizeSoundtrackFn    func(ctx context.Context, arg db.FinalizeSoundtrackParams) (db.Soundtrack, error)
	getSoundtrackFn         func(ctx context.Context, id int32) (db.Soundtrack, error)
	listSoundtracksFn       func(ctx context.Context, arg db.ListSoundtracksParams) ([]db.Soundtrack, error)
	deleteSoundtrackFn      func(ctx context.Context, id int32) error
	countBossesFn           func(ctx context.Context) (int64, error)
	countSoundtracksFn      func(ctx context.Context) (int64, error)
	initializeHeroFn        func(ctx context.Context, uuid uuid.UUID) (db.Hero, error)
	finalizeHeroFn          func(ctx context.Context, arg db.FinalizeHeroParams) (db.Hero, error)
	listHeroesFn            func(ctx context.Context, arg db.ListHeroesParams) ([]db.Hero, error)
	countHeroesFn           func(ctx context.Context) (int64, error)
}

type mockCloudStorage struct{}

func (m *mockCloudStorage) GeneratePresignedURL(ctx context.Context, key string, contentType string, expires time.Duration) (string, string, error) {
	return "http://upload.url", "http://public.url", nil
}

func (m *mockCloudStorage) DeleteFile(ctx context.Context, key string) error {
	return nil
}

func (m *mockCloudStorage) DeleteByPrefix(ctx context.Context, prefix string) error {
	return nil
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

func (m *mockAdminStore) ExecTx(ctx context.Context, fn func(q db.Querier) error) error {
	return fn(m)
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
	return 0, nil
}
func (m *mockAdminStore) CountForums(ctx context.Context) (int64, error) { return 0, nil }
func (m *mockAdminStore) CountLeaderboardEntries(ctx context.Context, challengeID int32) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) CountNearbyUsers(ctx context.Context, arg db.CountNearbyUsersParams) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) CountNotifications(ctx context.Context, arg db.CountNotificationsParams) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) CountParticipants(ctx context.Context, challengeID int32) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) CountPostsInForum(ctx context.Context, forumID int32) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) CountUnreadNotifications(ctx context.Context, userID int32) (int64, error) {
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
	return db.UserConnection{}, nil
}
func (m *mockAdminStore) CreateExercise(ctx context.Context, arg db.CreateExerciseParams) (db.Exercise, error) {
	return db.Exercise{}, nil
}
func (m *mockAdminStore) CreateForum(ctx context.Context, arg db.CreateForumParams) (db.Forum, error) {
	return db.Forum{}, nil
}
func (m *mockAdminStore) CreateHeroSkill(ctx context.Context, arg db.CreateHeroSkillParams) (db.HeroSkill, error) {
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
	return db.Notification{}, nil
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
func (m *mockAdminStore) DeactivateDevicePushToken(ctx context.Context, arg db.DeactivateDevicePushTokenParams) (int64, error) {
	return 0, nil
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
	return nil
}
func (m *mockAdminStore) DeleteForum(ctx context.Context, id int32) error { return nil }
func (m *mockAdminStore) DeleteFuturePlannedLogs(ctx context.Context, arg db.DeleteFuturePlannedLogsParams) error {
	return nil
}
func (m *mockAdminStore) DeleteHeroSkill(ctx context.Context, id int32) error { return nil }
func (m *mockAdminStore) DeletePlannedMealPlanLogsInRange(ctx context.Context, arg db.DeletePlannedMealPlanLogsInRangeParams) error {
	return nil
}
func (m *mockAdminStore) DeletePostReaction(ctx context.Context, arg db.DeletePostReactionParams) error {
	return nil
}
func (m *mockAdminStore) DeleteStoreItem(ctx context.Context, id int32) error { return nil }
func (m *mockAdminStore) DeleteUser(ctx context.Context, id int32) error      { return nil }
func (m *mockAdminStore) FindNearbyUsers(ctx context.Context, arg db.FindNearbyUsersParams) ([]db.FindNearbyUsersRow, error) {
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
	return db.ForumComment{}, nil
}
func (m *mockAdminStore) GetCommentReactionSummary(ctx context.Context, arg db.GetCommentReactionSummaryParams) (db.GetCommentReactionSummaryRow, error) {
	return db.GetCommentReactionSummaryRow{}, nil
}
func (m *mockAdminStore) GetConnection(ctx context.Context, arg db.GetConnectionParams) (db.UserConnection, error) {
	return db.UserConnection{}, nil
}
func (m *mockAdminStore) GetDailyNutritionDiary(ctx context.Context, arg db.GetDailyNutritionDiaryParams) ([]db.UserNutritionLog, error) {
	return nil, nil
}
func (m *mockAdminStore) GetExerciseInfo(ctx context.Context, exerciseID string) (db.GetExerciseInfoRow, error) {
	return db.GetExerciseInfoRow{}, nil
}
func (m *mockAdminStore) GetForumById(ctx context.Context, id int32) (db.Forum, error) {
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
	return db.GetNotificationDetailByIDRow{}, nil
}
func (m *mockAdminStore) GetParticipant(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
	return db.ChallengeParticipant{}, nil
}
func (m *mockAdminStore) GetPendingConnectionRequests(ctx context.Context, userID int32) ([]db.GetPendingConnectionRequestsRow, error) {
	return nil, nil
}
func (m *mockAdminStore) GetPostById(ctx context.Context, id int32) (db.ForumPost, error) {
	return db.ForumPost{}, nil
}
func (m *mockAdminStore) GetPostReactionSummary(ctx context.Context, arg db.GetPostReactionSummaryParams) (db.GetPostReactionSummaryRow, error) {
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
	return db.ForumComment{}, nil
}
func (m *mockAdminStore) GetRecentDuplicatePost(ctx context.Context, arg db.GetRecentDuplicatePostParams) (db.ForumPost, error) {
	return db.ForumPost{}, nil
}
func (m *mockAdminStore) GetSessionSummary(ctx context.Context, arg db.GetSessionSummaryParams) (db.GetSessionSummaryRow, error) {
	return db.GetSessionSummaryRow{}, nil
}
func (m *mockAdminStore) GetStoreItem(ctx context.Context, id int32) (db.StoreItem, error) {
	return db.StoreItem{}, nil
}
func (m *mockAdminStore) GetUserById(ctx context.Context, id int32) (db.User, error) {
	return db.User{}, nil
}
func (m *mockAdminStore) GetUserConnections(ctx context.Context, userID int32) ([]db.GetUserConnectionsRow, error) {
	return nil, nil
}
func (m *mockAdminStore) GetUserDistance(ctx context.Context, arg db.GetUserDistanceParams) (sql.NullFloat64, error) {
	return sql.NullFloat64{}, nil
}
func (m *mockAdminStore) GetUserHero(ctx context.Context, arg db.GetUserHeroParams) (db.UserHero, error) {
	return db.UserHero{}, nil
}
func (m *mockAdminStore) GetUserLocation(ctx context.Context, userID int32) (db.GetUserLocationRow, error) {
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
	return nil, nil
}
func (m *mockAdminStore) ListExercises(ctx context.Context, arg db.ListExercisesParams) ([]db.ListExercisesRow, error) {
	return nil, nil
}
func (m *mockAdminStore) ListForum(ctx context.Context, arg db.ListForumParams) ([]db.Forum, error) {
	return nil, nil
}
func (m *mockAdminStore) ListHeroSkills(ctx context.Context, heroID int32) ([]db.HeroSkill, error) {
	return nil, nil
}
func (m *mockAdminStore) ListImagesByTarget(ctx context.Context, arg db.ListImagesByTargetParams) ([]db.ListImagesByTargetRow, error) {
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
func (m *mockAdminStore) ListNotifications(ctx context.Context, arg db.ListNotificationsParams) ([]db.ListNotificationsRow, error) {
	return nil, nil
}
func (m *mockAdminStore) ListPostInForum(ctx context.Context, arg db.ListPostInForumParams) ([]db.ListPostInForumRow, error) {
	return nil, nil
}
func (m *mockAdminStore) ListPublicMealPlans(ctx context.Context, arg db.ListPublicMealPlansParams) ([]db.ListPublicMealPlansRow, error) {
	return nil, nil
}
func (m *mockAdminStore) ListPublicWorkouts(ctx context.Context, arg db.ListPublicWorkoutsParams) ([]db.ListPublicWorkoutsRow, error) {
	return nil, nil
}
func (m *mockAdminStore) ListStoreItems(ctx context.Context, arg db.ListStoreItemsParams) ([]db.StoreItem, error) {
	return nil, nil
}
func (m *mockAdminStore) ListUserCheckins(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error) {
	return nil, nil
}
func (m *mockAdminStore) ListUserHeroes(ctx context.Context, userID int32) ([]db.ListUserHeroesRow, error) {
	return nil, nil
}
func (m *mockAdminStore) ListUserRedemptions(ctx context.Context, arg db.ListUserRedemptionsParams) ([]db.UserRedemption, error) {
	return nil, nil
}
func (m *mockAdminStore) LogWorkoutSet(ctx context.Context, arg db.LogWorkoutSetParams) (db.WorkoutExerciseSessionSet, error) {
	return db.WorkoutExerciseSessionSet{}, nil
}
func (m *mockAdminStore) MarkAllNotificationsRead(ctx context.Context, userID int32) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) MarkNotificationRead(ctx context.Context, arg db.MarkNotificationReadParams) (db.Notification, error) {
	return db.Notification{}, nil
}
func (m *mockAdminStore) MarkNotificationsRead(ctx context.Context, arg db.MarkNotificationsReadParams) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) RegisterDevicePushToken(ctx context.Context, arg db.RegisterDevicePushTokenParams) (db.DevicePushToken, error) {
	return db.DevicePushToken{}, nil
}
func (m *mockAdminStore) ReviewApplication(ctx context.Context, arg db.ReviewApplicationParams) (db.ProfessionalApplication, error) {
	return db.ProfessionalApplication{}, nil
}
func (m *mockAdminStore) SubtractUserChallengePoints(ctx context.Context, arg db.SubtractUserChallengePointsParams) (int32, error) {
	return 0, nil
}
func (m *mockAdminStore) SubtractUserCoins(ctx context.Context, arg db.SubtractUserCoinsParams) (int32, error) {
	return 0, nil
}
func (m *mockAdminStore) SumUserCheckinValue(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error) {
	return 0, nil
}
func (m *mockAdminStore) UpdateBoss(ctx context.Context, arg db.UpdateBossParams) (db.Boss, error) {
	return db.Boss{}, nil
}
func (m *mockAdminStore) UpdateConnectionStatus(ctx context.Context, arg db.UpdateConnectionStatusParams) (db.UserConnection, error) {
	return db.UserConnection{}, nil
}
func (m *mockAdminStore) UpdateForum(ctx context.Context, arg db.UpdateForumParams) (db.Forum, error) {
	return db.Forum{}, nil
}
func (m *mockAdminStore) UpdateMealPlanTotalCalories(ctx context.Context, dollar_1 sql.NullInt32) (db.MealPlan, error) {
	return db.MealPlan{}, nil
}
func (m *mockAdminStore) UpdateRedemptionStatus(ctx context.Context, arg db.UpdateRedemptionStatusParams) (db.UserRedemption, error) {
	return db.UserRedemption{}, nil
}
func (m *mockAdminStore) UpdateStoreItem(ctx context.Context, arg db.UpdateStoreItemParams) (db.StoreItem, error) {
	return db.StoreItem{}, nil
}
func (m *mockAdminStore) UpdateUser(ctx context.Context, arg db.UpdateUserParams) (db.UpdateUserRow, error) {
	return db.UpdateUserRow{}, nil
}
func (m *mockAdminStore) UpdateUserRole(ctx context.Context, arg db.UpdateUserRoleParams) (db.User, error) {
	return db.User{}, nil
}
func (m *mockAdminStore) UpdateWorkoutImage(ctx context.Context, arg db.UpdateWorkoutImageParams) (db.UpdateWorkoutImageRow, error) {
	return db.UpdateWorkoutImageRow{}, nil
}
func (m *mockAdminStore) UpgradeUserHero(ctx context.Context, arg db.UpgradeUserHeroParams) (db.UserHero, error) {
	return db.UserHero{}, nil
}
func (m *mockAdminStore) UpsertCommentReaction(ctx context.Context, arg db.UpsertCommentReactionParams) (db.Reaction, error) {
	return db.Reaction{}, nil
}
func (m *mockAdminStore) UpsertDailyCheckin(ctx context.Context, arg db.UpsertDailyCheckinParams) (db.ChallengeCheckin, error) {
	return db.ChallengeCheckin{}, nil
}
func (m *mockAdminStore) UpsertPostReaction(ctx context.Context, arg db.UpsertPostReactionParams) (db.Reaction, error) {
	return db.Reaction{}, nil
}
func (m *mockAdminStore) CreatePostTx(ctx context.Context, arg db.CreatePostTxParams) (db.CreatePostTxResult, error) {
	return db.CreatePostTxResult{}, nil
}
func (m *mockAdminStore) CreateCommentTx(ctx context.Context, arg db.CreateCommentTxParams) (db.CreateCommentTxResult, error) {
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
	return nil, nil
}
func (m *mockAdminStore) SearchFoodsByNormalizedName(ctx context.Context, query string, limit int32) ([]db.Food, error) {
	return nil, nil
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
	authGroup.GET("/api/get_upload_url", server.GeneratePresignedURLForUpload)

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

func TestAdminListUsersAPI(t *testing.T) {
	adminUser := db.User{
		ID:        int32(util.RandomInt(1, 100)),
		Email:     util.RandomEmail(),
		FirstName: util.RandomString(5),
		LastName:  util.RandomString(5),
		Role:      db.UserRoleADMIN,
	}

	normalUser := db.User{
		ID:   int32(util.RandomInt(101, 200)),
		Role: db.UserRoleUSER,
	}

	users := []db.User{
		adminUser,
		{ID: int32(util.RandomInt(201, 300)), Email: util.RandomEmail(), Role: db.UserRoleUSER},
	}

	testCases := []struct {
		name          string
		query         string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			query:       "?page_id=1&page_size=5",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.listUsersFn = func(ctx context.Context, arg db.ListUsersParams) ([]db.User, error) {
					require.Equal(t, int32(5), arg.LimitCount)
					require.Equal(t, int32(0), arg.OffsetCount)
					return users, nil
				}
				m.countTotalUsersFn = func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) {
					return 2, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:        "Unauthorized User",
			query:       "?page_id=1&page_size=5",
			requestUser: &normalUser,
			setupMock:   func(m *mockAdminStore) {},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name:        "Filter by Role",
			query:       "?page_id=1&page_size=5&role=ADMIN",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.listUsersFn = func(ctx context.Context, arg db.ListUsersParams) ([]db.User, error) {
					require.Equal(t, db.NullUserRole{UserRole: db.UserRoleADMIN, Valid: true}, arg.Role)
					return []db.User{adminUser}, nil
				}
				m.countTotalUsersFn = func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) {
					require.Equal(t, db.NullUserRole{UserRole: db.UserRoleADMIN, Valid: true}, arg.Role)
					return 1, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:        "Filter by Weight",
			query:       "?page_id=1&page_size=5&min_weight=70&max_weight=80",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.listUsersFn = func(ctx context.Context, arg db.ListUsersParams) ([]db.User, error) {
					require.Equal(t, sql.NullFloat64{Float64: 70.0, Valid: true}, arg.MinWeight)
					require.Equal(t, sql.NullFloat64{Float64: 80.0, Valid: true}, arg.MaxWeight)
					return users, nil
				}
				m.countTotalUsersFn = func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) {
					return 2, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/admin/users%s", tc.query)
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminListActiveUsersAPI(t *testing.T) {
	adminUser := db.User{
		ID:        int32(util.RandomInt(1, 100)),
		Email:     util.RandomEmail(),
		FirstName: util.RandomString(5),
		LastName:  util.RandomString(5),
		Role:      db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		query         string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			query:       "?page_id=1&page_size=5",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.listActiveUsersFn = func(ctx context.Context, arg db.ListActiveUsersParams) ([]db.User, error) {
					return []db.User{adminUser}, nil
				}
				m.countActiveUsersFn = func(ctx context.Context) (int64, error) {
					return 1, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/admin/users/active%s", tc.query)
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminCreateUserAPI(t *testing.T) {
	adminUser := db.User{
		ID:        int32(util.RandomInt(1, 100)),
		Email:     util.RandomEmail(),
		FirstName: util.RandomString(5),
		LastName:  util.RandomString(5),
		Role:      db.UserRoleADMIN,
	}

	newUserReq := AdminCreateUserRequest{
		FirstName:   util.RandomString(5),
		LastName:    util.RandomString(5),
		Email:       util.RandomEmail(),
		Password:    util.RandomString(8),
		Gender:      util.RandomString(4),
		DateOfBirth: time.Date(1995, 10, 15, 0, 0, 0, 0, time.UTC),
		HeightCm:    180.5,
		WeightKg:    70.0,
		Role:        db.UserRoleUSER,
		Goals:       []db.UserGoal{db.UserGoalWEIGHTLOSS},
		ActiveType:  db.ActiveTypeVERYACTIVE,
	}

	testCases := []struct {
		name          string
		body          gin.H
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"first_name":    newUserReq.FirstName,
				"last_name":     newUserReq.LastName,
				"email":         newUserReq.Email,
				"password":      newUserReq.Password,
				"gender":        newUserReq.Gender,
				"date_of_birth": newUserReq.DateOfBirth,
				"height_cm":     newUserReq.HeightCm,
				"weight_kg":     newUserReq.WeightKg,
				"role":          newUserReq.Role,
				"goals":         newUserReq.Goals,
				"active_type":   newUserReq.ActiveType,
				"latitude":      40.7128,
				"longitude":     -74.0060,
			},
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.getUserByMailFn = func(ctx context.Context, email string) (db.User, error) {
					return db.User{}, sql.ErrNoRows
				}
				m.createUserFn = func(ctx context.Context, arg db.CreateUserParams) (db.User, error) {
					require.Equal(t, "SRID=4326;POINT(-74.006000 40.712800)", arg.Location)
					return db.User{
						ID:        int32(util.RandomInt(2, 100)),
						FirstName: arg.FirstName,
						Email:     arg.Email,
						Role:      arg.Role,
					}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
		{
			name: "Conflict Email",
			body: gin.H{
				"first_name":    newUserReq.FirstName,
				"last_name":     newUserReq.LastName,
				"email":         newUserReq.Email,
				"password":      newUserReq.Password,
				"gender":        newUserReq.Gender,
				"date_of_birth": newUserReq.DateOfBirth,
				"height_cm":     newUserReq.HeightCm,
				"weight_kg":     newUserReq.WeightKg,
				"role":          newUserReq.Role,
				"goals":         newUserReq.Goals,
				"active_type":   newUserReq.ActiveType,
			},
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.getUserByMailFn = func(ctx context.Context, email string) (db.User, error) {
					return db.User{ID: 2}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusConflict, recorder.Code)
			},
		},
		{
			name: "Location Optional (Nil)",
			body: gin.H{
				"first_name":    newUserReq.FirstName,
				"last_name":     newUserReq.LastName,
				"email":         "newuser@example.com",
				"password":      newUserReq.Password,
				"gender":        newUserReq.Gender,
				"date_of_birth": newUserReq.DateOfBirth,
				"height_cm":     newUserReq.HeightCm,
				"weight_kg":     newUserReq.WeightKg,
				"role":          newUserReq.Role,
				"goals":         newUserReq.Goals,
				"active_type":   newUserReq.ActiveType,
				"latitude":      nil,
				"longitude":     nil,
			},
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.getUserByMailFn = func(ctx context.Context, email string) (db.User, error) {
					return db.User{}, sql.ErrNoRows
				}
				m.createUserFn = func(ctx context.Context, arg db.CreateUserParams) (db.User, error) {
					require.Nil(t, arg.Location)
					return db.User{
						ID:        int32(util.RandomInt(2, 100)),
						FirstName: arg.FirstName,
						Email:     arg.Email,
						Role:      arg.Role,
					}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tc.body)
			require.NoError(t, err)

			url := "/api/admin/users"
			request, err := http.NewRequest(http.MethodPost, url, bytes.NewReader(data))
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminGetStatisticsAPI(t *testing.T) {
	adminUser := db.User{
		ID:        int32(util.RandomInt(1, 100)),
		Email:     util.RandomEmail(),
		FirstName: util.RandomString(5),
		LastName:  util.RandomString(5),
		Role:      db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.countTotalUsersFn = func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) { return 100, nil }
				m.countActiveUsersFn = func(ctx context.Context) (int64, error) { return 50, nil }
				m.getDAUFn = func(ctx context.Context) (int64, error) { return 20, nil }
				m.getMAUFn = func(ctx context.Context) (int64, error) { return 80, nil }
				m.getRetentionRateFn = func(ctx context.Context, days string) (sql.NullFloat64, error) {
					return sql.NullFloat64{Float64: 15.5, Valid: true}, nil
				}
				m.getChurnRateFn = func(ctx context.Context) (sql.NullFloat64, error) {
					return sql.NullFloat64{Float64: 5.2, Valid: true}, nil
				}
				m.getGenderSegFn = func(ctx context.Context) ([]db.GetGenderSegmentationRow, error) {
					return []db.GetGenderSegmentationRow{{Gender: "male", Count: 60}, {Gender: "female", Count: 40}}, nil
				}
				m.getAgeSegFn = func(ctx context.Context) ([]db.GetAgeSegmentationRow, error) {
					return []db.GetAgeSegmentationRow{{AgeRange: "25-34", Count: 100}}, nil
				}
				m.getLocSegFn = func(ctx context.Context) ([]db.GetLocationSegmentationRow, error) {
					return []db.GetLocationSegmentationRow{{Region: "Vietnam", Count: 90}}, nil
				}
				m.getGoalSegFn = func(ctx context.Context) ([]db.GetGoalSegmentationRow, error) {
					return []db.GetGoalSegmentationRow{{Goal: db.UserGoalWEIGHTLOSS, Count: 50}}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				err := json.NewDecoder(recorder.Body).Decode(&resp)
				require.NoError(t, err)
				require.True(t, resp.Success)

				data := resp.Data
				summary := data["summary"].(map[string]interface{})
				require.Equal(t, float64(100), summary["total_users"])
				require.Equal(t, float64(20), summary["dau"])

				segments := data["segments"].(map[string]interface{})
				require.NotNil(t, segments["gender"])
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			url := "/api/admin/statistics"
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminCreateFoodAPI(t *testing.T) {
	adminUser := db.User{
		ID:    int32(util.RandomInt(1, 100)),
		Role:  db.UserRoleADMIN,
		Email: util.RandomEmail(),
	}

	foodReq := AdminCreateFoodRequest{
		Name:               "Test Food",
		Category:           db.FoodCategoryPACKAGED,
		Ingredients:        []string{"Ingredient 1", "Ingredient 2"},
		PortionDescription: []string{"100g"},
		Calories:           200,
		ProteinG:           10,
		CarbsG:             20,
		FatG:               5,
		IsPublic:           true,
	}

	testCases := []struct {
		name          string
		body          AdminCreateFoodRequest
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: foodReq,
			setupMock: func(m *mockAdminStore) {
				m.createFoodFn = func(ctx context.Context, arg db.CreateFoodParams) (db.Food, error) {
					require.Equal(t, foodReq.Name, arg.Name)
					require.Equal(t, foodReq.Calories, arg.Calories.Float64)
					return db.Food{
						ID:   1,
						Name: arg.Name,
					}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, &adminUser)
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tc.body)
			require.NoError(t, err)

			url := "/api/admin/food"
			request, err := http.NewRequest(http.MethodPost, url, bytes.NewReader(data))
			require.NoError(t, err)

			request.Header.Set("Authorization", "Bearer "+authToken)
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminExportReportPDFAPI(t *testing.T) {
	adminUser := db.User{
		ID:    int32(util.RandomInt(1, 100)),
		Role:  db.UserRoleADMIN,
		Email: util.RandomEmail(),
	}

	testCases := []struct {
		name          string
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			setupMock: func(m *mockAdminStore) {
				m.countTotalUsersFn = func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) { return 100, nil }
				m.countActiveUsersFn = func(ctx context.Context) (int64, error) { return 50, nil }
				m.getDAUFn = func(ctx context.Context) (int64, error) { return 20, nil }
				m.getMAUFn = func(ctx context.Context) (int64, error) { return 80, nil }
				m.getRetentionRateFn = func(ctx context.Context, days string) (sql.NullFloat64, error) {
					return sql.NullFloat64{Float64: 15.5, Valid: true}, nil
				}
				m.getChurnRateFn = func(ctx context.Context) (sql.NullFloat64, error) {
					return sql.NullFloat64{Float64: 5.2, Valid: true}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				require.Equal(t, "application/pdf", recorder.Header().Get("Content-Type"))
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, &adminUser)
			recorder := httptest.NewRecorder()

			url := "/api/admin/report/pdf"
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			request.Header.Set("Authorization", "Bearer "+authToken)
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminDeleteFoodAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		foodID        string
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name:   "OK",
			foodID: "1",
			setupMock: func(m *mockAdminStore) {
				m.getFoodFn = func(ctx context.Context, id int32) (db.Food, error) {
					return db.Food{
						ID:       1,
						ImageUrl: sql.NullString{String: "http://public.url/food.jpg", Valid: true},
					}, nil
				}
				m.deleteFoodFn = func(ctx context.Context, id int32) error {
					require.Equal(t, int32(1), id)
					return nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:      "Invalid ID",
			foodID:    "abc",
			setupMock: func(m *mockAdminStore) {},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]
		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, &adminUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/admin/food/%s", tc.foodID)
			request, err := http.NewRequest(http.MethodDelete, url, nil)
			require.NoError(t, err)

			request.Header.Set("Authorization", "Bearer "+authToken)
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminCreateExerciseAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	exerciseReq := AdminCreateExerciseRequest{
		ID:   "test-exercise",
		Name: "Test Exercise",
		Muscles: []AdminCreateExerciseMuscle{
			{Role: "primary", MuscleName: "chest"},
		},
		Instructions: []AdminCreateExerciseInstruction{
			{StepNo: 1, Text: "Do it"},
		},
		Images: []AdminCreateExerciseImage{
			{ImageUrl: "http://example.com/img.png"},
		},
	}

	testCases := []struct {
		name          string
		body          interface{}
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: exerciseReq,
			setupMock: func(m *mockAdminStore) {
				m.createExerciseTxFn = func(ctx context.Context, arg db.CreateExerciseTxParams) (db.CreateExerciseTxResult, error) {
					require.Equal(t, exerciseReq.ID, arg.ID)
					require.Equal(t, exerciseReq.Name, arg.Name)
					require.Len(t, arg.Muscles, 1)
					return db.CreateExerciseTxResult{
						Exercise: db.Exercise{ID: arg.ID, Name: arg.Name},
					}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]
		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, &adminUser)
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tc.body)
			require.NoError(t, err)

			url := "/api/admin/exercises"
			request, err := http.NewRequest(http.MethodPost, url, bytes.NewReader(data))
			require.NoError(t, err)

			request.Header.Set("Authorization", "Bearer "+authToken)
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminDeleteExerciseAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		exerciseID    string
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name:       "OK",
			exerciseID: "test-slug",
			setupMock: func(m *mockAdminStore) {
				m.getExerciseImagesByIdFn = func(ctx context.Context, id string) ([]db.GetExerciseImagesByIdRow, error) {
					return []db.GetExerciseImagesByIdRow{
						{ImageUrl: "http://public.url/ex1.jpg"},
						{ImageUrl: "http://public.url/ex2.jpg"},
					}, nil
				}
				m.deleteExerciseFn = func(ctx context.Context, id string) error {
					require.Equal(t, "test-slug", id)
					return nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]
		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, &adminUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/admin/exercises/%s", tc.exerciseID)
			request, err := http.NewRequest(http.MethodDelete, url, nil)
			require.NoError(t, err)

			request.Header.Set("Authorization", "Bearer "+authToken)
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminUploadURLAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}
	normalUser := db.User{
		ID:   int32(util.RandomInt(101, 200)),
		Role: db.UserRoleUSER,
	}

	testCases := []struct {
		name          string
		query         string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name:        "Exercise Upload OK (Admin)",
			query:       "?filename=test.png&file_type=image/png&upload_type=exercise&exercise_id=test-exercise",
			requestUser: &adminUser,
			setupMock:   func(m *mockAdminStore) {},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:        "Exercise Upload Forbidden (User)",
			query:       "?filename=test.png&file_type=image/png&upload_type=exercise",
			requestUser: &normalUser,
			setupMock:   func(m *mockAdminStore) {},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]
		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/get_upload_url%s", tc.query)
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			request.Header.Set("Authorization", "Bearer "+authToken)
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminInitBossUploadAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.initializeBossFn = func(ctx context.Context, u uuid.UUID) (db.Boss, error) {
					return db.Boss{Uuid: u}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]
		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			request, err := http.NewRequest(http.MethodPost, "/api/admin/bosses/setup", nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminFinalizeBossAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	bossUuid := uuid.New().String()
	bossReq := AdminFinalizeBossRequest{
		Uuid:        bossUuid,
		Name:        "Test Boss",
		Description: ptr("Test Description"),
		IdleUrl:     "http://public.url/idle.gif",
		AttackUrl:   "http://public.url/attack.gif",
		HurtUrl:     "http://public.url/hurt.gif",
		DeathUrl:    "http://public.url/death.gif",
		BaseHp:      5000,
		BaseDmg:     100,
		AttackSpeed: 2,
	}

	testCases := []struct {
		name          string
		body          gin.H
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"uuid":         bossReq.Uuid,
				"name":         bossReq.Name,
				"description":  bossReq.Description,
				"idle_url":     bossReq.IdleUrl,
				"attack_url":   bossReq.AttackUrl,
				"hurt_url":     bossReq.HurtUrl,
				"death_url":    bossReq.DeathUrl,
				"base_hp":      bossReq.BaseHp,
				"base_dmg":     bossReq.BaseDmg,
				"attack_speed": bossReq.AttackSpeed,
			},
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.finalizeBossFn = func(ctx context.Context, arg db.FinalizeBossParams) (db.Boss, error) {
					require.Equal(t, bossReq.Uuid, arg.Uuid.String())
					require.Equal(t, bossReq.Name, arg.Name.String)
					require.Equal(t, bossReq.BaseHp, arg.BaseHp.Int32)
					require.Equal(t, bossReq.BaseDmg, arg.BaseDmg.Int32)
					require.Equal(t, int32(bossReq.AttackSpeed), arg.AttackSpeed.Int32)
					return db.Boss{
						ID:   1,
						Name: sql.NullString{String: arg.Name.String, Valid: true},
					}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "Invalid Params",
			body: gin.H{
				"name": "", // Required
			},
			requestUser: &adminUser,
			setupMock:   func(m *mockAdminStore) {},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]
		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tc.body)
			require.NoError(t, err)

			request, err := http.NewRequest(http.MethodPost, "/api/admin/bosses", bytes.NewReader(data))
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminListBossesAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		query         string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			query:       "?page_id=1&page_size=5",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.listBossesFn = func(ctx context.Context, arg db.ListBossesParams) ([]db.Boss, error) {
					require.Equal(t, int64(5), arg.Limit)
					return []db.Boss{{ID: 1, Name: sql.NullString{String: "Boss 1", Valid: true}}}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]
		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/admin/bosses%s", tc.query)
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminDeleteBossAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		bossID        string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			bossID:      "1",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.getBossFn = func(ctx context.Context, id int32) (db.Boss, error) {
					return db.Boss{ID: 1, IdleUrl: sql.NullString{String: "http://public.url/idle.gif", Valid: true}}, nil
				}
				m.deleteBossFn = func(ctx context.Context, id int32) error {
					require.Equal(t, int32(1), id)
					return nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]
		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/admin/bosses/%s", tc.bossID)
			request, err := http.NewRequest(http.MethodDelete, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminInitSoundtrackUploadAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		query         string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			query:       "?file_type=audio/mpeg",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.initializeSoundtrackFn = func(ctx context.Context, u uuid.UUID) (db.Soundtrack, error) {
					return db.Soundtrack{Uuid: u}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:        "Invalid File Type",
			query:       "?file_type=video/mp4",
			requestUser: &adminUser,
			setupMock:   func(m *mockAdminStore) {},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusUnsupportedMediaType, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]
		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/admin/soundtracks/setup%s", tc.query)
			request, err := http.NewRequest(http.MethodPost, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminFinalizeSoundtrackAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	stUuid := uuid.New().String()
	stReq := AdminFinalizeSoundtrackRequest{
		Uuid:     stUuid,
		Name:     "Epic Bass",
		Url:      "http://public.url/epic.mp3",
		Format:   "audio/mpeg",
		Duration: 180,
	}

	testCases := []struct {
		name          string
		body          gin.H
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"uuid":     stReq.Uuid,
				"name":     stReq.Name,
				"url":      stReq.Url,
				"format":   stReq.Format,
				"duration": stReq.Duration,
			},
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.finalizeSoundtrackFn = func(ctx context.Context, arg db.FinalizeSoundtrackParams) (db.Soundtrack, error) {
					require.Equal(t, stReq.Uuid, arg.Uuid.String())
					require.Equal(t, stReq.Name, arg.Name.String)
					require.Equal(t, stReq.Format, arg.Format.String)
					require.Equal(t, stReq.Duration, arg.Duration.Int32)
					return db.Soundtrack{ID: 1, Name: sql.NullString{String: arg.Name.String, Valid: true}}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]
		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tc.body)
			require.NoError(t, err)

			request, err := http.NewRequest(http.MethodPost, "/api/admin/soundtracks", bytes.NewReader(data))
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminListSoundtracksAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		query         string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			query:       "?page_id=1&page_size=5",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.listSoundtracksFn = func(ctx context.Context, arg db.ListSoundtracksParams) ([]db.Soundtrack, error) {
					return []db.Soundtrack{{ID: 1, Name: sql.NullString{String: "Track 1", Valid: true}}}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]
		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/admin/soundtracks%s", tc.query)
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminDeleteSoundtrackAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		trackID       string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			trackID:     "1",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.getSoundtrackFn = func(ctx context.Context, id int32) (db.Soundtrack, error) {
					return db.Soundtrack{ID: 1, Url: sql.NullString{String: "http://public.url/epic.mp3", Valid: true}}, nil
				}
				m.deleteSoundtrackFn = func(ctx context.Context, id int32) error {
					return nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]
		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/admin/soundtracks/%s", tc.trackID)
			request, err := http.NewRequest(http.MethodDelete, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}
