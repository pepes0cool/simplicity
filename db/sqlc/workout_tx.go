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
	err := store.ExecTx(ctx, func(q Querier) error {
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
			ImageUrl:       workout.ImageUrl,
			CreatedAt:      workout.CreatedAt,
		}
		return nil
	})
	return res, err

}

type StartSessionParams struct {
	UserID    int32 `json:"user_id"`
	WorkoutID int32 `json:"workout_id"`
}

type StartSessionResult struct {
	Session    WorkoutSession              `json:"session"`
	Blueprints []SessionExercisesBlueprint `json:"blueprints"`
}

func (store *SQLStore) StartWorkoutSessionTx(ctx context.Context, arg StartSessionParams) (StartSessionResult, error) {
	var result StartSessionResult

	err := store.ExecTx(ctx, func(q Querier) error {
		templates, err := q.GetWorkoutTemplateForSession(ctx, GetWorkoutTemplateForSessionParams{
			WorkoutID: arg.WorkoutID,
			UserID:    sql.NullInt32{Int32: arg.UserID, Valid: true},
		})
		if err != nil {
			return err
		}
		if len(templates) == 0 {
			return sql.ErrNoRows
		}

		// 1. Get the workout
		firstRow := templates[0]

		// 2. Create the Session
		result.Session, err = q.CreateWorkoutSession(ctx, CreateWorkoutSessionParams{
			UserID: arg.UserID,
			WorkoutID: sql.NullInt32{
				Int32: arg.WorkoutID,
				Valid: true,
			},
			WorkoutTitleSnapshot: firstRow.WorkoutTitleSnapshot,
			WorkoutCategorySnapshot: NullWorkoutCategory{
				WorkoutCategory: firstRow.WorkoutCategorySnapshot,
				Valid:           true,
			},
			TotalCaloriesBurned: sql.NullFloat64{
				Float64: float64(firstRow.Calories),
				Valid:   true,
			},
		})
		if err != nil {
			return err
		}

		// 3. Loop through the exercises and create the blueprints
		for _, tmpl := range templates {
			blueprint, err := q.CreateSessionExerciseBlueprint(ctx, CreateSessionExerciseBlueprintParams{
				SessionID: result.Session.ID,
				ExerciseID: sql.NullString{
					String: tmpl.ExerciseID,
					Valid:  tmpl.ExerciseID != "",
				},
				ExerciseNameSnapshot: tmpl.ExerciseNameSnapshot,
				OrderNo:              tmpl.OrderNo,
				Sets:                 tmpl.Sets,
				Reps:                 tmpl.Reps,
				MinReps:              tmpl.MinReps,
				MaxReps:              tmpl.MaxReps,
				RestSeconds:          tmpl.RestSeconds,
				Tempo: sql.NullString{
					String: tmpl.Tempo.String,
					Valid:  tmpl.Tempo.Valid,
				},
				Unilateral: sql.NullBool{
					Bool:  tmpl.Unilateral.Bool,
					Valid: true,
				},
			})
			if err != nil {
				return err
			}
			result.Blueprints = append(result.Blueprints, blueprint)
		}

		return nil
	})

	return result, err
}

type CreateExerciseTxParams struct {
	CreateExerciseParams
	Muscles      []AddExerciseMuscleParams      `json:"muscles"`
	Instructions []AddExerciseInstructionParams `json:"instructions"`
	Images       []AddExerciseImageParams       `json:"images"`
}

type CreateExerciseTxResult struct {
	Exercise     Exercise              `json:"exercise"`
	Muscles      []ExerciseMuscle      `json:"muscles"`
	Instructions []ExerciseInstruction `json:"instructions"`
	Images       []ExerciseImage       `json:"images"`
}

func (store *SQLStore) CreateExerciseTx(ctx context.Context, arg CreateExerciseTxParams) (CreateExerciseTxResult, error) {
	var result CreateExerciseTxResult

	err := store.ExecTx(ctx, func(q Querier) error {
		var err error

		result.Exercise, err = q.CreateExercise(ctx, arg.CreateExerciseParams)
		if err != nil {
			return err
		}

		for _, m := range arg.Muscles {
			muscle, err := q.AddExerciseMuscle(ctx, AddExerciseMuscleParams{
				ExerciseID: result.Exercise.ID,
				Role:       m.Role,
				MuscleName: m.MuscleName,
			})
			if err != nil {
				return err
			}
			result.Muscles = append(result.Muscles, muscle)
		}

		for _, instr := range arg.Instructions {
			instruction, err := q.AddExerciseInstruction(ctx, AddExerciseInstructionParams{
				ExerciseID: result.Exercise.ID,
				StepNo:     instr.StepNo,
				Text:       instr.Text,
			})
			if err != nil {
				return err
			}
			result.Instructions = append(result.Instructions, instruction)
		}

		for _, img := range arg.Images {
			image, err := q.AddExerciseImage(ctx, AddExerciseImageParams{
				ExerciseID: result.Exercise.ID,
				ImageUrl:   img.ImageUrl,
				PositionNo: img.PositionNo,
			})
			if err != nil {
				return err
			}
			result.Images = append(result.Images, image)
		}

		return nil
	})

	return result, err
}
