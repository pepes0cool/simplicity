package api

import (
	"context"
	"testing"

	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

type fakeFoodLookupStore struct {
	exactFoods      []db.Food
	fallbackByQuery map[string][]db.Food
	exactCalls      int
}

func (f *fakeFoodLookupStore) FindFoodsByExactNames(ctx context.Context, names []string) ([]db.Food, error) {
	f.exactCalls++
	return f.exactFoods, nil
}

func (f *fakeFoodLookupStore) SearchFoodsByNormalizedName(ctx context.Context, query string, limit int32) ([]db.Food, error) {
	return f.fallbackByQuery[query], nil
}

func TestFoodLookupServicePrefersExactNameMatch(t *testing.T) {
	t.Parallel()

	store := &fakeFoodLookupStore{
		exactFoods: []db.Food{
			{ID: 10, Name: "Pho"},
			{ID: 11, Name: "Fried Chicken"},
		},
		fallbackByQuery: map[string][]db.Food{},
	}

	service := NewFoodLookupService(store)
	results, err := service.LookupFoods(context.Background(), []string{"pho", "FRIED CHICKEN"}, 5)
	require.NoError(t, err)
	require.Len(t, results, 2)
	require.Equal(t, int32(10), results[0].Food.ID)
	require.Equal(t, "exact_name", results[0].MatchType)
	require.Equal(t, "pho", results[0].MatchedLabel)
	require.Equal(t, int32(11), results[1].Food.ID)
	require.Equal(t, 1, store.exactCalls)
}

func TestFoodLookupServiceFallsBackToNormalizedName(t *testing.T) {
	t.Parallel()

	store := &fakeFoodLookupStore{
		fallbackByQuery: map[string][]db.Food{
			"pan fried dumplings": {
				{ID: 20, Name: "Pan-fried Dumplings"},
			},
		},
	}

	service := NewFoodLookupService(store)
	results, err := service.LookupFoods(context.Background(), []string{"Pan fried Dumplings"}, 5)
	require.NoError(t, err)
	require.Len(t, results, 1)
	require.Equal(t, int32(20), results[0].Food.ID)
	require.Equal(t, "normalized_name_exact", results[0].MatchType)
}

func TestNormalizeLookupText(t *testing.T) {
	t.Parallel()

	require.Equal(t, "pan fried dumplings", normalizeLookupText(" Pan-fried   Dumplings "))
	require.Equal(t, "pho bo", normalizeLookupText("Pho Bo"))
}
