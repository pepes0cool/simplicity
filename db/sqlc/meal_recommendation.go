package db

import (
	"context"
	"database/sql"
	"fmt"

	"github.com/lib/pq"
)

type UserPreferences struct {
	UserID        int32         `json:"user_id"`
	DietType      DietType      `json:"diet_type"`
	Allergies     []string      `json:"allergies"`
	Dislikes      []string      `json:"dislikes"`
	CalorieTarget sql.NullInt32 `json:"calorie_target"`
	CreatedAt     sql.NullTime  `json:"created_at"`
	UpdatedAt     sql.NullTime  `json:"updated_at"`
}

type ListFoodsByCaloriesParams struct {
	MinCalories float64
	MaxCalories float64
	Limit       int32
}

func (store *SQLStore) GetUserPreferences(ctx context.Context, userID int32) (UserPreferences, error) {
	const query = `
        SELECT user_id, diet_type, allergies, dislikes, calorie_target, created_at, updated_at
        FROM user_preferences
        WHERE user_id = $1
    `
	var prefs UserPreferences
	row := store.db.QueryRowContext(ctx, query, userID)
	err := row.Scan(
		&prefs.UserID,
		&prefs.DietType,
		pq.Array(&prefs.Allergies),
		pq.Array(&prefs.Dislikes),
		&prefs.CalorieTarget,
		&prefs.CreatedAt,
		&prefs.UpdatedAt,
	)
	return prefs, err
}

func (store *SQLStore) ListFoodsByCalories(ctx context.Context, arg ListFoodsByCaloriesParams) ([]Food, error) {
	const query = `
        SELECT
            id, name, image_url, category, ingredients, cooking_method, portion_description,
            calories, protein_g, carbs_g, fat_g, food_prob, created_by, is_public, created_at, updated_at
        FROM foods
        WHERE calories IS NOT NULL
          AND calories BETWEEN $1 AND $2
        ORDER BY random()
        LIMIT $3
    `
	rows, err := store.db.QueryContext(ctx, query, arg.MinCalories, arg.MaxCalories, arg.Limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var items []Food
	for rows.Next() {
		var i Food
		if err := rows.Scan(
			&i.ID,
			&i.Name,
			&i.ImageUrl,
			&i.Category,
			pq.Array(&i.Ingredients),
			&i.CookingMethod,
			pq.Array(&i.PortionDescription),
			&i.Calories,
			&i.ProteinG,
			&i.CarbsG,
			&i.FatG,
			&i.FoodProb,
			&i.CreatedBy,
			&i.IsPublic,
			&i.CreatedAt,
			&i.UpdatedAt,
		); err != nil {
			return nil, err
		}
		items = append(items, i)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	return items, nil
}

type CreateMealPlanParams struct {
	Title         string
	Description   sql.NullString
	CreatorID     int32
	IsPublic      bool
	TotalCalories sql.NullInt32
	DietTags      []DietType
}

type CreateMealPlanItemParams struct {
	MealPlanID         int32
	FoodID             int32
	DayNumber          sql.NullInt32
	MealTime           MealTime
	QuantityMultiplier sql.NullFloat64
	OrderNo            int32
}

type WeeklyMealPlanItem struct {
	FoodID   int32
	Day      int32
	MealTime MealTime
	OrderNo  int32
}

type SaveWeeklyMealPlanParams struct {
	CreatorID     int32
	Title         string
	Description   string
	TotalCalories int32
	DietTags      []DietType
	Items         []WeeklyMealPlanItem
}

func (q *Queries) CreateMealPlan(ctx context.Context, arg CreateMealPlanParams) (int32, error) {
	const query = `
        INSERT INTO meal_plans (title, description, creator_id, is_public, total_calories, diet_tags)
        VALUES ($1, $2, $3, $4, $5, $6)
        RETURNING id
    `
	row := q.db.QueryRowContext(ctx, query,
		arg.Title,
		arg.Description,
		arg.CreatorID,
		arg.IsPublic,
		arg.TotalCalories,
		pq.Array(arg.DietTags),
	)
	var id int32
	if err := row.Scan(&id); err != nil {
		return 0, err
	}
	return id, nil
}

func (q *Queries) CreateMealPlanItem(ctx context.Context, arg CreateMealPlanItemParams) error {
	const query = `
        INSERT INTO meal_plan_items (meal_plan_id, food_id, day_number, meal_time, quantity_multiplier, order_no)
        VALUES ($1, $2, $3, $4, $5, $6)
    `
	_, err := q.db.ExecContext(ctx, query,
		arg.MealPlanID,
		arg.FoodID,
		arg.DayNumber,
		arg.MealTime,
		arg.QuantityMultiplier,
		arg.OrderNo,
	)
	return err
}

func (store *SQLStore) SaveWeeklyMealPlan(ctx context.Context, arg SaveWeeklyMealPlanParams) (int32, error) {
	if len(arg.Items) == 0 {
		return 0, fmt.Errorf("no meal plan items")
	}

	var planID int32
	err := store.ExecTx(ctx, func(q *Queries) error {
		id, err := q.CreateMealPlan(ctx, CreateMealPlanParams{
			Title:         arg.Title,
			Description:   sql.NullString{String: arg.Description, Valid: arg.Description != ""},
			CreatorID:     arg.CreatorID,
			IsPublic:      false,
			TotalCalories: sql.NullInt32{Int32: arg.TotalCalories, Valid: arg.TotalCalories > 0},
			DietTags:      arg.DietTags,
		})
		if err != nil {
			return err
		}

		for _, item := range arg.Items {
			err = q.CreateMealPlanItem(ctx, CreateMealPlanItemParams{
				MealPlanID:         id,
				FoodID:             item.FoodID,
				DayNumber:          sql.NullInt32{Int32: item.Day, Valid: item.Day > 0},
				MealTime:           item.MealTime,
				QuantityMultiplier: sql.NullFloat64{Valid: false},
				OrderNo:            item.OrderNo,
			})
			if err != nil {
				return err
			}
		}

		planID = id
		return nil
	})
	return planID, err
}
