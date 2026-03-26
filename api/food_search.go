package api

import (
	"fmt"
	"log"
	"net/http"
	"strconv"
	"strings"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type FoodSearchItemResponse struct {
	ID                 int32    `json:"id"`
	Name               string   `json:"name"`
	ImageURL           *string  `json:"image_url"`
	Category           *string  `json:"category"`
	Ingredients        []string `json:"ingredients"`
	CookingMethod      *string  `json:"cooking_method"`
	PortionDescription []string `json:"portion_description"`
	Calories           *float64 `json:"calories"`
	ProteinG           *float64 `json:"protein_g"`
	CarbsG             *float64 `json:"carbs_g"`
	FatG               *float64 `json:"fat_g"`
}

func (server *Server) SearchFoods(ctx *gin.Context) {
	query := strings.TrimSpace(ctx.Query("q"))
	category := strings.TrimSpace(ctx.Query("category"))
	page := parsePositiveInt(ctx.Query("page"), 1)
	limit := parsePositiveInt(ctx.Query("limit"), 20)
	if limit > 50 {
		limit = 50
	}
	offset := (page - 1) * limit

	if query == "" {
		ctx.JSON(http.StatusOK, ResponseAPI{
			Success: true,
			Data: map[string]interface{}{
				"page":      page,
				"page_size": limit,
				"total":     0,
				"foods":     []FoodSearchItemResponse{},
			},
		})
		return
	}

	if foods, total, err := server.searchFoodsWithMeili(ctx, query, category, limit, offset); err == nil {
		ctx.JSON(http.StatusOK, ResponseAPI{
			Success: true,
			Data: map[string]interface{}{
				"page":      page,
				"page_size": limit,
				"total":     total,
				"foods":     foods,
			},
		})
		return
	} else if err != nil {
		log.Printf("SearchFoods meili fallback: query=%q category=%q err=%v", query, category, err)
	}

	foods, total, err := server.searchFoodsWithDB(ctx, query, category, limit, offset)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "FOOD_SEARCH_FAILED", "Unable to search foods right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"page":      page,
			"page_size": limit,
			"total":     total,
			"foods":     foods,
		},
	})
}

func (server *Server) searchFoodsWithMeili(ctx *gin.Context, query, category string, limit, offset int) ([]FoodSearchItemResponse, int, error) {
	if server.meili == nil {
		return nil, 0, errMeiliNotFound
	}
	if strings.TrimSpace(server.meili.apiKey) == "" {
		return nil, 0, errMeiliNotFound
	}

	result, err := server.meili.SearchFoods(ctx, query, category, limit, offset)
	if err != nil {
		return nil, 0, err
	}

	items := make([]FoodSearchItemResponse, 0, len(result.Hits))
	for _, hit := range result.Hits {
		items = append(items, foodSearchItemFromMeili(hit))
	}

	return items, result.EstimatedTotalHits, nil
}

func (server *Server) searchFoodsWithDB(ctx *gin.Context, query, category string, limit, offset int) ([]FoodSearchItemResponse, int, error) {
	searchLimit := limit + offset
	if searchLimit < limit {
		searchLimit = limit
	}
	if searchLimit > 200 {
		searchLimit = 200
	}

	foods, err := server.store.SearchFoodsByNormalizedName(ctx, query, int32(searchLimit))
	if err != nil {
		return nil, 0, err
	}

	category = strings.ToUpper(strings.TrimSpace(category))
	filtered := make([]db.Food, 0, len(foods))
	for _, food := range foods {
		if category != "" {
			if !food.Category.Valid || string(food.Category.FoodCategory) != category {
				continue
			}
		}
		filtered = append(filtered, food)
	}

	total := len(filtered)
	if offset >= total {
		return []FoodSearchItemResponse{}, total, nil
	}

	end := offset + limit
	if end > total {
		end = total
	}

	items := make([]FoodSearchItemResponse, 0, end-offset)
	for _, food := range filtered[offset:end] {
		items = append(items, foodSearchItemFromDB(food))
	}

	return items, total, nil
}

func foodSearchItemFromDB(food db.Food) FoodSearchItemResponse {
	resp := FoodSearchItemResponse{
		ID:                 food.ID,
		Name:               food.Name,
		Ingredients:        ensureStringSlice(food.Ingredients),
		PortionDescription: ensureStringSlice(food.PortionDescription),
	}

	if food.ImageUrl.Valid {
		resp.ImageURL = &food.ImageUrl.String
	}
	if food.Category.Valid {
		category := string(food.Category.FoodCategory)
		resp.Category = &category
	}
	if food.CookingMethod.Valid {
		resp.CookingMethod = &food.CookingMethod.String
	}
	if food.Calories.Valid {
		resp.Calories = &food.Calories.Float64
	}
	if food.ProteinG.Valid {
		resp.ProteinG = &food.ProteinG.Float64
	}
	if food.CarbsG.Valid {
		resp.CarbsG = &food.CarbsG.Float64
	}
	if food.FatG.Valid {
		resp.FatG = &food.FatG.Float64
	}

	return resp
}

func foodSearchItemFromMeili(hit map[string]interface{}) FoodSearchItemResponse {
	return FoodSearchItemResponse{
		ID:                 int32(meiliIntValue(hit["id"])),
		Name:               meiliStringValue(hit["name"]),
		ImageURL:           meiliStringPointer(hit["image_url"]),
		Category:           meiliStringPointer(hit["category"]),
		Ingredients:        meiliStringList(hit["ingredients"]),
		CookingMethod:      meiliStringPointer(hit["cooking_method"]),
		PortionDescription: meiliStringList(hit["portion_description"]),
		Calories:           meiliFloatPointer(hit["calories"]),
		ProteinG:           meiliFloatPointer(hit["protein_g"]),
		CarbsG:             meiliFloatPointer(hit["carbs_g"]),
		FatG:               meiliFloatPointer(hit["fat_g"]),
	}
}

func ensureStringSlice(items []string) []string {
	if items == nil {
		return []string{}
	}
	return items
}

func meiliStringValue(raw interface{}) string {
	value := strings.TrimSpace(meiliString(raw))
	return value
}

func meiliStringPointer(raw interface{}) *string {
	value := strings.TrimSpace(meiliString(raw))
	if value == "" {
		return nil
	}
	return &value
}

func meiliString(raw interface{}) string {
	switch value := raw.(type) {
	case string:
		return value
	case []byte:
		return string(value)
	default:
		if value == nil {
			return ""
		}
		return fmt.Sprint(value)
	}
}

func meiliIntValue(raw interface{}) int {
	switch value := raw.(type) {
	case int:
		return value
	case int32:
		return int(value)
	case int64:
		return int(value)
	case float64:
		return int(value)
	case float32:
		return int(value)
	default:
		text := strings.TrimSpace(meiliString(raw))
		if text == "" {
			return 0
		}
		result, err := strconv.Atoi(text)
		if err != nil {
			floatResult, floatErr := strconv.ParseFloat(text, 64)
			if floatErr != nil {
				return 0
			}
			return int(floatResult)
		}
		return result
	}
}

func meiliFloatPointer(raw interface{}) *float64 {
	switch value := raw.(type) {
	case float64:
		return &value
	case float32:
		v := float64(value)
		return &v
	case int:
		v := float64(value)
		return &v
	case int32:
		v := float64(value)
		return &v
	case int64:
		v := float64(value)
		return &v
	default:
		text := strings.TrimSpace(meiliString(raw))
		if text == "" {
			return nil
		}
		v, err := strconv.ParseFloat(text, 64)
		if err != nil {
			return nil
		}
		return &v
	}
}

func meiliStringList(raw interface{}) []string {
	items, ok := raw.([]interface{})
	if !ok {
		return []string{}
	}
	out := make([]string, 0, len(items))
	for _, item := range items {
		text := strings.TrimSpace(meiliString(item))
		if text == "" {
			continue
		}
		out = append(out, text)
	}
	if out == nil {
		return []string{}
	}
	return out
}
