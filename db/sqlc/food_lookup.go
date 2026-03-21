package db

import (
	"context"
	"strings"

	"github.com/lib/pq"
)

const findFoodsByExactNames = `
SELECT id, name, image_url, category, ingredients, cooking_method, portion_description,
       calories, protein_g, carbs_g, fat_g, food_prob, created_by, is_public, created_at, updated_at
FROM foods
WHERE lower(trim(name)) = ANY($1::text[])
ORDER BY food_prob DESC NULLS LAST, id ASC
`

const searchFoodsByNormalizedName = `
SELECT id, name, image_url, category, ingredients, cooking_method, portion_description,
       calories, protein_g, carbs_g, fat_g, food_prob, created_by, is_public, created_at, updated_at
FROM foods
WHERE regexp_replace(lower(name), '[^a-z0-9]+', ' ', 'g') LIKE '%' || $1 || '%'
ORDER BY
    CASE
        WHEN regexp_replace(lower(name), '[^a-z0-9]+', ' ', 'g') = $1 THEN 0
        WHEN regexp_replace(lower(name), '[^a-z0-9]+', ' ', 'g') LIKE $1 || '%' THEN 1
        ELSE 2
    END,
    food_prob DESC NULLS LAST,
    id ASC
LIMIT $2
`

func (store *SQLStore) FindFoodsByExactNames(ctx context.Context, names []string) ([]Food, error) {
	if len(names) == 0 {
		return []Food{}, nil
	}

	normalized := make([]string, 0, len(names))
	seen := make(map[string]struct{}, len(names))
	for _, name := range names {
		key := strings.ToLower(strings.TrimSpace(name))
		if key == "" {
			continue
		}
		if _, exists := seen[key]; exists {
			continue
		}
		seen[key] = struct{}{}
		normalized = append(normalized, key)
	}
	if len(normalized) == 0 {
		return []Food{}, nil
	}

	rows, err := store.db.QueryContext(ctx, findFoodsByExactNames, pq.Array(normalized))
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	return scanFoods(rows)
}

func (store *SQLStore) SearchFoodsByNormalizedName(ctx context.Context, query string, limit int32) ([]Food, error) {
	query = normalizeFoodSearchQuery(query)
	if query == "" {
		return []Food{}, nil
	}
	if limit <= 0 {
		limit = 5
	}

	rows, err := store.db.QueryContext(ctx, searchFoodsByNormalizedName, query, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	return scanFoods(rows)
}

func normalizeFoodSearchQuery(raw string) string {
	raw = strings.ToLower(strings.TrimSpace(raw))
	if raw == "" {
		return ""
	}

	var b strings.Builder
	b.Grow(len(raw))
	lastSpace := false
	for _, r := range raw {
		switch {
		case r >= 'a' && r <= 'z':
			b.WriteRune(r)
			lastSpace = false
		case r >= '0' && r <= '9':
			b.WriteRune(r)
			lastSpace = false
		default:
			if !lastSpace {
				b.WriteByte(' ')
				lastSpace = true
			}
		}
	}

	return strings.TrimSpace(b.String())
}

func scanFoods(rows interface {
	Next() bool
	Scan(dest ...interface{}) error
	Err() error
}) ([]Food, error) {
	var items []Food
	for rows.Next() {
		var food Food
		if err := rows.Scan(
			&food.ID,
			&food.Name,
			&food.ImageUrl,
			&food.Category,
			pq.Array(&food.Ingredients),
			&food.CookingMethod,
			pq.Array(&food.PortionDescription),
			&food.Calories,
			&food.ProteinG,
			&food.CarbsG,
			&food.FatG,
			&food.FoodProb,
			&food.CreatedBy,
			&food.IsPublic,
			&food.CreatedAt,
			&food.UpdatedAt,
		); err != nil {
			return nil, err
		}
		items = append(items, food)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	if items == nil {
		return []Food{}, nil
	}
	return items, nil
}
