package db

import (
	"context"
	"database/sql"
)

type ExerciseInput struct {
	ExerciseID  string `json:"exercise_id"`
	OrderNo     int32  `json:"order_no"`
	Sets        int32  `json:"sets"`
	Reps        int32  `json:"reps"`
	MinReps     int32  `json:"min_reps"`
	MaxReps     int32  `json:"max_reps"`
	RestSeconds int32  `json:"rest_seconds"`
	Tempo       string `json:"tempo"`
	Unilateral  bool   `json:"unilateral"`
}
type CreateWorkoutRequest struct {
	Title          string          `json:"title"`
	Description    string          `json:"description"`
	Difficulty     string          `json:"difficulty"`
	Category       string          `json:"category"`
	DurationMin    int32           `json:"duration_min"`
	CaloriesBurned int32           `json:"calories_burned"`
	CreatedBy      int32           `json:"created_by"`
	CreatedFor     sql.NullInt32   `json:"created_for"`
	Published      bool            `json:"published"`
	Exercises      []ExerciseInput `json:"exercises"`
	ImageUrl       string          `json:"image_url"`
}

func (store *SQLStore) CreateWorkoutTx(ctx context.Context, arg CreateWorkoutRequest) (Workout, error) {
	var res Workout
	err := store.ExecTx(ctx, func(q *Queries) error {
		workout, err := q.CreateWorkout(ctx, CreateWorkoutParams{
			Title:          arg.Title,
			Description:    arg.Description,
			Difficulty:     DifficultyLevel(arg.Difficulty),
			Category:       WorkoutCategory(arg.Category),
			DurationMin:    arg.DurationMin,
			CaloriesBurned: arg.CaloriesBurned,
			CreatedBy:      arg.CreatedBy,
			CreatedFor:     arg.CreatedFor,
			Column8:        sql.NullBool{Bool: arg.Published, Valid: true},
			ImageUrl:       arg.ImageUrl,
		})
		if err != nil {
			return err
		}

		for _, ex := range arg.Exercises {
			err = q.AddWorkoutExercise(ctx, AddWorkoutExerciseParams{
				WorkoutID:   workout.ID,
				ExerciseID:  ex.ExerciseID,
				OrderNo:     ex.OrderNo,
				Sets:        ex.Sets,
				Reps:        ex.Reps,
				MinReps:     ex.MinReps,
				MaxReps:     ex.MaxReps,
				RestSeconds: ex.RestSeconds,
				Tempo:       sql.NullString{String: ex.Tempo, Valid: ex.Tempo != ""},
				Column10:    sql.NullBool{Bool: ex.Unilateral, Valid: true},
			})
			if err != nil {
				return err
			}
		}
		res = Workout{
			ID:             workout.ID,
			Title:          workout.Title,
			Description:    workout.Description,
			Difficulty:     workout.Difficulty,
			Category:       workout.Category,
			DurationMin:    workout.DurationMin,
			CaloriesBurned: workout.CaloriesBurned,
			CreatedBy:      workout.CreatedBy,
			CreatedFor:     workout.CreatedFor,
			Published:      workout.Published,
		}
		return nil
	})
	return res, err

}
