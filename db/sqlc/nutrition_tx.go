package db

import (
	"context"
	"database/sql"
	"errors"
	"time"

	"github.com/lib/pq"
)

type CreateMealPlanTxParams struct {
	Title                 string
	Description           sql.NullString
	CreatorID             int32
	CreatedFor            sql.NullInt32
	IsPublic              sql.NullBool
	DietTags              []DietType
	ImageURL              sql.NullString
	SourceAiPlanID        sql.NullInt32
	SourceAiPlanDayNumber sql.NullInt32
	Source                MealPlanSource
	IsCurrent             bool
	IsRecommended         bool
	Items                 []CreateMealPlanItemParams
}

type CreateMealPlanTxResult struct {
	MealPlan MealPlan
	Items    []MealPlanItem
}

func (store *SQLStore) CreateMealPlanTx(ctx context.Context, arg CreateMealPlanTxParams) (CreateMealPlanTxResult, error) {
	var result CreateMealPlanTxResult

	err := store.ExecTx(ctx, func(q Querier) error {
		var err error

		if arg.Source == MealPlanSourceAIGENERATED && arg.CreatedFor.Valid {
			if arg.IsCurrent {
				if err := q.ClearCurrentAIMealPlans(ctx, arg.CreatedFor); err != nil {
					return err
				}
			}
			if arg.IsRecommended {
				if err := q.ClearRecommendedAIMealPlans(ctx, arg.CreatedFor); err != nil {
					return err
				}
			}
		}

		if arg.Source == MealPlanSourceAIGENERATED && arg.SourceAiPlanID.Valid && arg.SourceAiPlanDayNumber.Valid {
			result.MealPlan, err = upsertLinkedAIMealPlan(ctx, q, arg)
		} else {
			result.MealPlan, err = q.CreateMealPlan(ctx, CreateMealPlanParams{
				Title:                 arg.Title,
				Description:           arg.Description,
				CreatorID:             arg.CreatorID,
				CreatedFor:            arg.CreatedFor,
				IsPublic:              arg.IsPublic,
				DietTags:              arg.DietTags,
				ImageUrl:              arg.ImageURL,
				SourceAiPlanID:        arg.SourceAiPlanID,
				SourceAiPlanDayNumber: arg.SourceAiPlanDayNumber,
				Source:                arg.Source,
				IsCurrent:             arg.IsCurrent,
				IsRecommended:         arg.IsRecommended,
			})
		}
		if err != nil {
			return err
		}

		for _, itemArg := range arg.Items {
			itemArg.MealPlanID = result.MealPlan.ID
			if !itemArg.FoodID.Valid {
				return sql.ErrNoRows
			}

			food, err := q.GetFood(ctx, itemArg.FoodID.Int32)
			if err != nil {
				return err
			}
			itemArg.FoodNameSnapshot = sql.NullString{String: food.Name, Valid: food.Name != ""}
			itemArg.FoodCategorySnapshot = food.Category
			if food.Calories.Valid {
				itemArg.FoodCaloriesSnapshot = food.Calories.Float64
			}
			if food.ProteinG.Valid {
				itemArg.FoodProteinSnapshot = food.ProteinG.Float64
			}
			if food.CarbsG.Valid {
				itemArg.FoodCarbsSnapshot = food.CarbsG.Float64
			}
			if food.FatG.Valid {
				itemArg.FoodFatSnapshot = food.FatG.Float64
			}
			itemArg.FoodImageUrlSnapshot = food.ImageUrl

			createdItem, err := q.CreateMealPlanItem(ctx, itemArg)
			if err != nil {
				return err
			}

			result.Items = append(result.Items, createdItem)
		}
		updatedPlan, err := q.UpdateMealPlanTotalCalories(ctx, sql.NullInt32{Int32: result.MealPlan.ID, Valid: true})
		if err != nil {
			return err
		}
		result.MealPlan = updatedPlan

		return nil
	})

	return result, err
}

func upsertLinkedAIMealPlan(ctx context.Context, q Querier, arg CreateMealPlanTxParams) (MealPlan, error) {
	queries := q.(*Queries)
	var existing MealPlan
	row := queries.db.QueryRowContext(ctx, `
		SELECT id, title, description, creator_id, is_public, total_calories, diet_tags,
		       created_at, updated_at, created_for, image_url, source_ai_plan_id,
		       source_ai_plan_day_number, source, is_current, is_recommended
		FROM meal_plans
		WHERE creator_id = $1
		  AND source_ai_plan_id = $2
		  AND source_ai_plan_day_number = $3
		  AND source = 'AI_GENERATED'
		ORDER BY updated_at DESC, id DESC
		LIMIT 1
		FOR UPDATE`, arg.CreatorID, arg.SourceAiPlanID, arg.SourceAiPlanDayNumber)
	err := row.Scan(
		&existing.ID,
		&existing.Title,
		&existing.Description,
		&existing.CreatorID,
		&existing.IsPublic,
		&existing.TotalCalories,
		pq.Array(&existing.DietTags),
		&existing.CreatedAt,
		&existing.UpdatedAt,
		&existing.CreatedFor,
		&existing.ImageUrl,
		&existing.SourceAiPlanID,
		&existing.SourceAiPlanDayNumber,
		&existing.Source,
		&existing.IsCurrent,
		&existing.IsRecommended,
	)
	if err != nil && !errors.Is(err, sql.ErrNoRows) {
		return MealPlan{}, err
	}
	if errors.Is(err, sql.ErrNoRows) {
		return q.CreateMealPlan(ctx, CreateMealPlanParams{
			Title:                 arg.Title,
			Description:           arg.Description,
			CreatorID:             arg.CreatorID,
			CreatedFor:            arg.CreatedFor,
			IsPublic:              arg.IsPublic,
			DietTags:              arg.DietTags,
			ImageUrl:              arg.ImageURL,
			SourceAiPlanID:        arg.SourceAiPlanID,
			SourceAiPlanDayNumber: arg.SourceAiPlanDayNumber,
			Source:                arg.Source,
			IsCurrent:             arg.IsCurrent,
			IsRecommended:         arg.IsRecommended,
		})
	}

	var updated MealPlan
	row = queries.db.QueryRowContext(ctx, `
		UPDATE meal_plans
		SET title = $1,
		    description = $2,
		    created_for = $3,
		    is_public = $4,
		    diet_tags = $5,
		    image_url = $6,
		    source_ai_plan_id = $7,
		    source_ai_plan_day_number = $8,
		    source = $9,
		    is_current = $10,
		    is_recommended = $11,
		    updated_at = NOW()
		WHERE id = $12
		  AND creator_id = $13
		RETURNING id, title, description, creator_id, is_public, total_calories, diet_tags,
		          created_at, updated_at, created_for, image_url, source_ai_plan_id,
		          source_ai_plan_day_number, source, is_current, is_recommended`,
		arg.Title,
		arg.Description,
		arg.CreatedFor,
		arg.IsPublic,
		pq.Array(arg.DietTags),
		arg.ImageURL,
		arg.SourceAiPlanID,
		arg.SourceAiPlanDayNumber,
		arg.Source,
		arg.IsCurrent,
		arg.IsRecommended,
		existing.ID,
		arg.CreatorID,
	)
	err = row.Scan(
		&updated.ID,
		&updated.Title,
		&updated.Description,
		&updated.CreatorID,
		&updated.IsPublic,
		&updated.TotalCalories,
		pq.Array(&updated.DietTags),
		&updated.CreatedAt,
		&updated.UpdatedAt,
		&updated.CreatedFor,
		&updated.ImageUrl,
		&updated.SourceAiPlanID,
		&updated.SourceAiPlanDayNumber,
		&updated.Source,
		&updated.IsCurrent,
		&updated.IsRecommended,
	)
	if err != nil {
		return MealPlan{}, err
	}

	if _, err := queries.db.ExecContext(ctx, `DELETE FROM meal_plan_items WHERE meal_plan_id = $1`, updated.ID); err != nil {
		return MealPlan{}, err
	}
	if _, err := queries.db.ExecContext(ctx, `
		DELETE FROM meal_plans
		WHERE creator_id = $1
		  AND source_ai_plan_id = $2
		  AND source_ai_plan_day_number = $3
		  AND source = 'AI_GENERATED'
		  AND id <> $4`, arg.CreatorID, arg.SourceAiPlanID, arg.SourceAiPlanDayNumber, updated.ID); err != nil {
		return MealPlan{}, err
	}

	return updated, nil
}

type ApplyMealPlanTxParams struct {
	UserID     int32
	MealPlanID int32
	StartDate  time.Time
}

func (store *SQLStore) ApplyMealPlanTx(ctx context.Context, arg ApplyMealPlanTxParams) error {
	return store.ExecTx(ctx, func(q Querier) error {
		// 1. Fetch the new plan items
		items, err := q.ListMealPlanItemsWithFood(ctx, arg.MealPlanID)
		if err != nil {
			return err
		}
		if len(items) == 0 {
			return nil
		}

		err = q.DeleteFuturePlannedLogs(ctx, DeleteFuturePlannedLogsParams{
			UserID:      arg.UserID,
			CurrentDate: arg.StartDate,
		})
		if err != nil {
			return err
		}

		for _, item := range items {
			dayOffset := 0
			if item.DayNumber.Valid {
				dayOffset = int(item.DayNumber.Int32) - 1
			}
			targetDate := arg.StartDate.AddDate(0, 0, dayOffset)

			multiplier := 1.0
			if item.QuantityMultiplier.Valid {
				multiplier = item.QuantityMultiplier.Float64
			}

			logArgs := CreateNutritionLogParams{
				UserID:          arg.UserID,
				FoodID:          item.FoodID,
				MealPlanID:      sql.NullInt32{Int32: item.MealPlanID, Valid: true},
				LogDate:         targetDate,
				MealTime:        item.MealTime,
				NameSnapshot:    item.FoodName,
				PortionConsumed: sql.NullFloat64{Float64: multiplier, Valid: true},
				Status:          LogStatusPLANNED,
			}

			logArgs.CaloriesLogged = item.FoodCalories * multiplier
			logArgs.ProteinLogged = sql.NullFloat64{Float64: item.FoodProtein * multiplier, Valid: true}
			logArgs.CarbsLogged = sql.NullFloat64{Float64: item.FoodCarbs * multiplier, Valid: true}
			logArgs.FatLogged = sql.NullFloat64{Float64: item.FoodFat * multiplier, Valid: true}
			if item.FoodImageUrl.Valid {
				logArgs.ImageUrl = sql.NullString{String: item.FoodImageUrl.String, Valid: true}
			}

			_, err = q.CreateNutritionLog(ctx, logArgs)
			if err != nil {
				return err
			}
		}

		return nil
	})
}
