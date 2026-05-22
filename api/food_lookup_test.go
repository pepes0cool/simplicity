package api

import (
	"context"
	"database/sql"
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

func TestFoodLookupServiceDeduplicatesByNormalizedName(t *testing.T) {
	t.Parallel()

	store := &fakeFoodLookupStore{
		fallbackByQuery: map[string][]db.Food{
			"pho bo": {
				{ID: 31, Name: "Pho Bo"},
				{ID: 32, Name: "Pho-Bo"},
				{ID: 33, Name: "Pho Bo"},
			},
		},
	}

	service := NewFoodLookupService(store)
	results, err := service.LookupFoods(context.Background(), []string{"Pho Bo"}, 5)
	require.NoError(t, err)
	require.Len(t, results, 1)
	require.Equal(t, int32(31), results[0].Food.ID)
	require.Equal(t, "normalized_name_exact", results[0].MatchType)
}

func TestNormalizeLookupText(t *testing.T) {
	t.Parallel()

	require.Equal(t, "pan fried dumplings", normalizeLookupText(" Pan-fried   Dumplings "))
	require.Equal(t, "pho bo", normalizeLookupText("Pho Bo"))
}

func TestNewFoodLookupService(t *testing.T) {
	store := &fakeFoodLookupStore{}

	t.Run("Valid Store", func(t *testing.T) {
		got := NewFoodLookupService(store)
		require.NotNil(t, got)
		require.Equal(t, store, got.store)
	})

	t.Run("Nil Store", func(t *testing.T) {
		got := NewFoodLookupService(nil)
		require.Nil(t, got)
	})
}

func TestFoodLookupService_LookupFoods(t *testing.T) {
	store := &fakeFoodLookupStore{
		exactFoods: []db.Food{{ID: 1, Name: "Apple"}},
		fallbackByQuery: map[string][]db.Food{
			"banana": {{ID: 2, Name: "Banana"}},
		},
	}
	s := NewFoodLookupService(store)

	tests := []struct {
		name    string
		labels  []string
		limit   int
		wantLen int
		wantErr bool
	}{
		{
			name:    "Success with exact and fallback",
			labels:  []string{"apple", "banana"},
			limit:   5,
			wantLen: 2,
			wantErr: false,
		},
		{
			name:    "Empty labels",
			labels:  []string{},
			limit:   5,
			wantLen: 0,
			wantErr: false,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := s.LookupFoods(context.Background(), tt.labels, tt.limit)
			if (err != nil) != tt.wantErr {
				t.Fatalf("LookupFoods() error = %v, wantErr %v", err, tt.wantErr)
			}
			require.Len(t, got, tt.wantLen)
		})
	}
}

func TestFoodLookupService_upsertCandidate(t *testing.T) {
	s := &FoodLookupService{}
	target := make(map[int32]FoodLookupCandidate)

	c1 := FoodLookupCandidate{Food: db.Food{ID: 1}, RankScore: 100}
	c2 := FoodLookupCandidate{Food: db.Food{ID: 1}, RankScore: 200}

	s.upsertCandidate(target, c1)
	require.Equal(t, 100.0, target[1].RankScore)

	s.upsertCandidate(target, c2)
	require.Equal(t, 200.0, target[1].RankScore)
}

func Test_normalizeLookupText(t *testing.T) {
	type args struct {
		raw string
	}
	tests := []struct {
		name string
		args args
		want string
	}{
		{
			name: "Basic",
			args: args{raw: " Pan-fried   Dumplings "},
			want: "pan fried dumplings",
		},
		{
			name: "Numbers",
			args: args{raw: "Coke 500ml"},
			want: "coke 500ml",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := normalizeLookupText(tt.args.raw); got != tt.want {
				t.Errorf("normalizeLookupText() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_exactRank(t *testing.T) {
	type args struct {
		labelIndex int
		food       db.Food
	}
	tests := []struct {
		name string
		args args
		want float64
	}{
		{
			name: "Rank with index 0",
			args: args{
				labelIndex: 0,
				food:       db.Food{FoodProb: sql.NullFloat64{Float64: 0.5, Valid: true}},
			},
			want: 1000.5,
		},
		{
			name: "Rank with index 1",
			args: args{
				labelIndex: 1,
				food:       db.Food{FoodProb: sql.NullFloat64{Float64: 0.5, Valid: true}},
			},
			want: 990.5,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := exactRank(tt.args.labelIndex, tt.args.food); got != tt.want {
				t.Errorf("exactRank() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_fallbackRank(t *testing.T) {
	type args struct {
		labelIndex      int
		normalizedLabel string
		food            db.Food
	}
	tests := []struct {
		name  string
		args  args
		want  float64
		want1 string
		want2 bool
	}{
		{
			name: "Exact match",
			args: args{
				labelIndex:      0,
				normalizedLabel: "pho",
				food:            db.Food{Name: "Pho", FoodProb: sql.NullFloat64{Float64: 0.1, Valid: true}},
			},
			want:  900.1,
			want1: "normalized_name_exact",
			want2: true,
		},
		{
			name: "Prefix match",
			args: args{
				labelIndex:      0,
				normalizedLabel: "fried chicken",
				food:            db.Food{Name: "Fried Chicken Burger", FoodProb: sql.NullFloat64{Float64: 0.2, Valid: true}},
			},
			want:  850.2,
			want1: "normalized_name_prefix",
			want2: true,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, got1, got2 := fallbackRank(tt.args.labelIndex, tt.args.normalizedLabel, tt.args.food)
			require.InDelta(t, tt.want, got, 0.001)
			require.Equal(t, tt.want1, got1)
			require.Equal(t, tt.want2, got2)
		})
	}
}

func Test_prepareLookupLabels(t *testing.T) {
	type args struct {
		labels []string
	}
	tests := []struct {
		name string
		args args
		want []*preparedLookupLabel
	}{
		{
			name: "Basic",
			args: args{labels: []string{" Pho ", "PHO", " Fried-Chicken "}},
			want: []*preparedLookupLabel{
				{original: "Pho", exactKey: "pho", searchKey: "pho", position: 0},
				{original: "Fried-Chicken", exactKey: "fried-chicken", searchKey: "fried chicken", position: 1},
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := prepareLookupLabels(tt.args.labels)

			require.Len(t, got, len(tt.want))
			for i := range got {
				require.Equal(t, tt.want[i].original, got[i].original)
				require.Equal(t, tt.want[i].exactKey, got[i].exactKey)
				require.Equal(t, tt.want[i].searchKey, got[i].searchKey)
				require.Equal(t, tt.want[i].position, got[i].position)
			}
		})
	}
}

func Test_overlapScore(t *testing.T) {
	type args struct {
		label string
		name  string
	}
	tests := []struct {
		name string
		args args
		want float64
	}{
		{
			name: "Full match",
			args: args{label: "fried chicken", name: "fried chicken burger"},
			want: 1.0,
		},
		{
			name: "Partial match",
			args: args{label: "fried chicken", name: "chicken soup"},
			want: 0.5,
		},
		{
			name: "No match",
			args: args{label: "apple", name: "orange juice"},
			want: 0.0,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := overlapScore(tt.args.label, tt.args.name); got != tt.want {
				t.Errorf("overlapScore() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_nullableScore(t *testing.T) {
	type args struct {
		value sql.NullFloat64
	}
	tests := []struct {
		name string
		args args
		want float64
	}{
		{
			name: "Valid",
			args: args{value: sql.NullFloat64{Float64: 0.8, Valid: true}},
			want: 0.8,
		},
		{
			name: "Invalid",
			args: args{value: sql.NullFloat64{Float64: 0.8, Valid: false}},
			want: 0.0,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := nullableScore(tt.args.value); got != tt.want {
				t.Errorf("nullableScore() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_rankedLookupCandidates(t *testing.T) {
	items := map[int32]FoodLookupCandidate{
		1: {Food: db.Food{ID: 1}, RankScore: 100},
		2: {Food: db.Food{ID: 2}, RankScore: 300},
		3: {Food: db.Food{ID: 3}, RankScore: 200},
	}

	t.Run("Sorts by rank score", func(t *testing.T) {
		got := rankedLookupCandidates(items, 5)
		require.Len(t, got, 3)
		require.Equal(t, int32(2), got[0].Food.ID)
		require.Equal(t, int32(3), got[1].Food.ID)
		require.Equal(t, int32(1), got[2].Food.ID)
	})

	t.Run("Applies limit", func(t *testing.T) {
		got := rankedLookupCandidates(items, 2)
		require.Len(t, got, 2)
		require.Equal(t, int32(2), got[0].Food.ID)
		require.Equal(t, int32(3), got[1].Food.ID)
	})
}
