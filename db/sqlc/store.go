package db

import (
	"context"
	"database/sql"
	"fmt"
	"time"
)

// Store defines all functions to execute db queries and transactions
type Store interface {
	Querier
	ExecTx(ctx context.Context, fn func(q Querier) error) error
	ListChallengesEndingBetween(ctx context.Context, start time.Time, end time.Time) ([]Challenge, error)
	ListChallengesEndedBetween(ctx context.Context, start time.Time, end time.Time) ([]Challenge, error)
	ListJoinedParticipantUserIDsByChallenge(ctx context.Context, challengeID int32) ([]int32, error)
	ListChallengeRecommendationUserIDs(ctx context.Context, challengeID int32, limit int32) ([]int32, error)
	ListAIPlanRecommendationCandidates(ctx context.Context, limit int32) ([]AIPlanRecommendationCandidate, error)
	ListMealPlanRecommendationCandidates(ctx context.Context, limit int32) ([]MealPlanRecommendationCandidate, error)
	ListWorkoutRecommendationCandidates(ctx context.Context, limit int32) ([]WorkoutRecommendationCandidate, error)

	// Forum Tx
	CreatePostTx(ctx context.Context, arg CreatePostTxParams) (CreatePostTxResult, error)
	CreateCommentTx(ctx context.Context, arg CreateCommentTxParams) (CreateCommentTxResult, error)

	// Nutrition Tx
	CreateMealPlanTx(ctx context.Context, arg CreateMealPlanTxParams) (CreateMealPlanTxResult, error)
	ApplyMealPlanTx(ctx context.Context, arg ApplyMealPlanTxParams) error

	// Workout Tx
	CreateWorkoutTx(ctx context.Context, arg CreateWorkoutRequest) (Workout, error)
	StartWorkoutSessionTx(ctx context.Context, arg StartSessionParams) (StartSessionResult, error)

	// Exercise Tx
	CreateExerciseTx(ctx context.Context, arg CreateExerciseTxParams) (CreateExerciseTxResult, error)

	// Store Tx
	RedeemStoreItemTx(ctx context.Context, arg RedeemStoreItemTxParams) (RedeemStoreItemTxResult, error)

	// Food Lookup
	FindFoodsByExactNames(ctx context.Context, names []string) ([]Food, error)
	SearchFoodsByNormalizedName(ctx context.Context, query string, limit int32) ([]Food, error)
}

// SQLStore provides all functions to execute SQL queries and transactions
type SQLStore struct {
	db *sql.DB
	*Queries
}

// NewStore creates a new store
func NewStore(db *sql.DB) *SQLStore {
	return &SQLStore{
		db:      db,
		Queries: New(db),
	}
}

// ExecTx executes a function within a database transaction
func (store *SQLStore) ExecTx(ctx context.Context, fn func(q Querier) error) error {
	tx, err := store.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}

	q := New(tx)
	err = fn(q)
	if err != nil {
		if rbErr := tx.Rollback(); rbErr != nil {
			return fmt.Errorf("tx err: %v, rb err: %v", err, rbErr)
		}
		return err
	}

	return tx.Commit()
}
