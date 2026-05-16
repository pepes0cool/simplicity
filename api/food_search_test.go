package api

import (
	"context"
	"database/sql"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/util"
	"github.com/stretchr/testify/require"
)

func TestServer_SearchFoods(t *testing.T) {
	tests := []struct {
		name          string
		query         string
		buildStubs    func(store *mockAdminStore)
		meili         *MeiliClient
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:  "Empty query",
			query: "q=",
			buildStubs: func(store *mockAdminStore) {
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:  "DB Fallback Success",
			query: "q=apple",
			buildStubs: func(store *mockAdminStore) {
				store.searchFoodsByNormalizedNameFn = func(ctx context.Context, query string, limit int32) ([]db.Food, error) {
					return []db.Food{{ID: 1, Name: "Apple"}}, nil
				}
			},
			meili: nil, // Triggers fallback
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				require.Contains(t, recorder.Body.String(), "Apple")
			},
		},
		{
			name:  "DB Fallback Failure",
			query: "q=apple",
			buildStubs: func(store *mockAdminStore) {
				store.searchFoodsByNormalizedNameFn = func(ctx context.Context, query string, limit int32) ([]db.Food, error) {
					return nil, sql.ErrConnDone
				}
			},
			meili: nil,
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{
				store: store,
				meili: tt.meili,
				util:  &Util{config: util.Config{}},
			}
			recorder := httptest.NewRecorder()

			url := "/api/foods/search?" + tt.query
			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = httptest.NewRequest(http.MethodGet, url, nil)

			server.SearchFoods(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_searchFoodsWithMeili(t *testing.T) {
	t.Run("Meili not configured", func(t *testing.T) {
		server := &Server{meili: nil}
		_, _, err := server.searchFoodsWithMeili(nil, "apple", "", 10, 0)
		require.Error(t, err)
		require.Equal(t, errMeiliNotFound, err)
	})
}
func TestServer_searchFoodsWithDB(t *testing.T) {
	secret := util.RandomString(32)
	config := util.Config{
		TokenSymmetricKey: secret,
	}

	t.Run("Filters by category", func(t *testing.T) {
		store := &mockAdminStore{
			searchFoodsByNormalizedNameFn: func(ctx context.Context, query string, limit int32) ([]db.Food, error) {
				return []db.Food{
					{ID: 1, Name: "Apple", Category: db.NullFoodCategory{FoodCategory: db.FoodCategoryPACKAGED, Valid: true}},
					{ID: 2, Name: "Banana", Category: db.NullFoodCategory{FoodCategory: db.FoodCategoryHOMEMADE, Valid: true}},
				}, nil
			},
		}
		server := &Server{
			store: store,
			util:  &Util{config: config},
		}

		foods, total, err := server.searchFoodsWithDB(nil, "apple", "PACKAGED", 10, 0)
		require.NoError(t, err)
		require.Equal(t, 1, total)
		require.Len(t, foods, 1)
		require.Equal(t, int32(1), foods[0].ID)
	})
}

func Test_foodSearchItemFromDB(t *testing.T) {
	food := db.Food{
		ID:       1,
		Name:     "Apple",
		Calories: sql.NullFloat64{Float64: 52, Valid: true},
	}
	got := foodSearchItemFromDB(food)
	require.Equal(t, int32(1), got.ID)
	require.Equal(t, "Apple", got.Name)
	require.Equal(t, 52.0, *got.Calories)
}

func Test_foodSearchItemFromMeili(t *testing.T) {
	hit := map[string]interface{}{
		"id":       "1",
		"name":     "Apple",
		"calories": 52.0,
	}
	got := foodSearchItemFromMeili(hit)
	require.Equal(t, int32(1), got.ID)
	require.Equal(t, "Apple", got.Name)
	require.Equal(t, 52.0, *got.Calories)
}

func Test_ensureStringSlice(t *testing.T) {
	require.Equal(t, []string{}, ensureStringSlice(nil))
	require.Equal(t, []string{"a"}, ensureStringSlice([]string{"a"}))
}

func Test_meiliStringValue(t *testing.T) {
	require.Equal(t, "hello", meiliStringValue(" hello "))
	require.Equal(t, "123", meiliStringValue(123))
}

func Test_meiliStringPointer(t *testing.T) {
	require.Nil(t, meiliStringPointer(""))
	require.Equal(t, "hello", *meiliStringPointer("hello"))
}

func Test_meiliString(t *testing.T) {
	require.Equal(t, "hello", meiliString("hello"))
	require.Equal(t, "123", meiliString(123))
	require.Equal(t, "", meiliString(nil))
}

func Test_meiliIntValue(t *testing.T) {
	require.Equal(t, 123, meiliIntValue(123))
	require.Equal(t, 123, meiliIntValue("123"))
	require.Equal(t, 123, meiliIntValue(123.0))
}

func Test_meiliFloatPointer(t *testing.T) {
	require.Equal(t, 12.5, *meiliFloatPointer(12.5))
	require.Equal(t, 12.0, *meiliFloatPointer(12))
	require.Nil(t, meiliFloatPointer(""))
}

func Test_meiliStringList(t *testing.T) {
	require.Equal(t, []string{"a", "b"}, meiliStringList([]interface{}{"a", "b"}))
	require.Equal(t, []string{}, meiliStringList("not a list"))
}
