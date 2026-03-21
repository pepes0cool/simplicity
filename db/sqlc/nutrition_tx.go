package db

import (
	"context"
	"database/sql"
	"time"
)

type CreateMealPlanTxParams struct {
	Title       string
	Description sql.NullString
	CreatorID   int32
	CreatedFor  sql.NullInt32
	IsPublic    sql.NullBool
	DietTags    []DietType
	ImageURL    sql.NullString
	Items       []CreateMealPlanItemParams
}

type CreateMealPlanTxResult struct {
	MealPlan MealPlan
	Items    []MealPlanItem
}

func (store *SQLStore) CreateMealPlanTx(ctx context.Context, arg CreateMealPlanTxParams) (CreateMealPlanTxResult, error) {
	var result CreateMealPlanTxResult

	err := store.ExecTx(ctx, func(q *Queries) error {
		var err error

		result.MealPlan, err = q.CreateMealPlan(ctx, CreateMealPlanParams{
			Title:       arg.Title,
			Description: arg.Description,
			CreatorID:   arg.CreatorID,
			CreatedFor:  arg.CreatedFor,
			IsPublic:    arg.IsPublic,
			DietTags:    arg.DietTags,
			ImageUrl:    arg.ImageURL,
		})
		if err != nil {
			return err
		}

		for _, itemArg := range arg.Items {
			itemArg.MealPlanID = result.MealPlan.ID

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

type ApplyMealPlanTxParams struct {
	UserID     int32
	MealPlanID int32
	StartDate  time.Time
}

func (store *SQLStore) ApplyMealPlanTx(ctx context.Context, arg ApplyMealPlanTxParams) error {
	return store.ExecTx(ctx, func(q *Queries) error {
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
				FoodID:          sql.NullInt32{Int32: item.FoodID, Valid: true},
				MealPlanID:      sql.NullInt32{Int32: item.MealPlanID, Valid: true},
				LogDate:         targetDate,
				MealTime:        item.MealTime,
				NameSnapshot:    item.FoodName,
				PortionConsumed: sql.NullFloat64{Float64: multiplier, Valid: true},
				Status:          LogStatusPLANNED,
			}

			if item.FoodCalories.Valid {
				logArgs.CaloriesLogged = item.FoodCalories.Float64 * multiplier
			}
			if item.FoodProtein.Valid {
				logArgs.ProteinLogged = sql.NullFloat64{Float64: item.FoodProtein.Float64 * multiplier, Valid: true}
			}
			if item.FoodCarbs.Valid {
				logArgs.CarbsLogged = sql.NullFloat64{Float64: item.FoodCarbs.Float64 * multiplier, Valid: true}
			}
			if item.FoodFat.Valid {
				logArgs.FatLogged = sql.NullFloat64{Float64: item.FoodFat.Float64 * multiplier, Valid: true}
			}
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
