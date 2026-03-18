package db

import (
	"context"
	"database/sql"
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
