package api

import (
	"context"
	"database/sql"
	"fmt"
	"sort"
	"strings"

	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type FoodLookupStore interface {
	FindFoodsByExactNames(ctx context.Context, names []string) ([]db.Food, error)
	SearchFoodsByNormalizedName(ctx context.Context, query string, limit int32) ([]db.Food, error)
}

type FoodLookupCandidate struct {
	Food         db.Food `json:"food"`
	MatchedLabel string  `json:"matched_label"`
	MatchType    string  `json:"match_type"`
	RankScore    float64 `json:"rank_score"`
}

type FoodLookupService struct {
	store FoodLookupStore
}

func NewFoodLookupService(store FoodLookupStore) *FoodLookupService {
	if store == nil {
		return nil
	}
	return &FoodLookupService{store: store}
}

func (s *FoodLookupService) LookupFoods(ctx context.Context, labels []string, limit int) ([]FoodLookupCandidate, error) {
	if s == nil || s.store == nil {
		return nil, fmt.Errorf("food lookup service is not configured")
	}
	if limit <= 0 {
		limit = 5
	}

	prepared := prepareLookupLabels(labels)
	if len(prepared) == 0 {
		return []FoodLookupCandidate{}, nil
	}

	exactNames := make([]string, 0, len(prepared))
	for _, item := range prepared {
		exactNames = append(exactNames, item.exactKey)
	}

	byID := make(map[int32]FoodLookupCandidate)
	exactFoods, err := s.store.FindFoodsByExactNames(ctx, exactNames)
	if err != nil {
		return nil, err
	}
	for _, food := range exactFoods {
		foodKey := strings.ToLower(strings.TrimSpace(food.Name))
		for _, item := range prepared {
			if foodKey != item.exactKey {
				continue
			}
			s.upsertCandidate(byID, FoodLookupCandidate{
				Food:         food,
				MatchedLabel: item.original,
				MatchType:    "exact_name",
				RankScore:    exactRank(item.position, food),
			})
			item.matched = true
			break
		}
	}

	for _, item := range prepared {
		if item.matched || len(byID) >= limit {
			continue
		}
		foods, err := s.store.SearchFoodsByNormalizedName(ctx, item.searchKey, int32(limit))
		if err != nil {
			return nil, err
		}
		for _, food := range foods {
			score, matchType, ok := fallbackRank(item.position, item.searchKey, food)
			if !ok {
				continue
			}
			s.upsertCandidate(byID, FoodLookupCandidate{
				Food:         food,
				MatchedLabel: item.original,
				MatchType:    matchType,
				RankScore:    score,
			})
		}
	}

	return rankedLookupCandidates(byID, limit), nil
}

func (s *FoodLookupService) upsertCandidate(target map[int32]FoodLookupCandidate, candidate FoodLookupCandidate) {
	existing, exists := target[candidate.Food.ID]
	if !exists || candidate.RankScore > existing.RankScore {
		target[candidate.Food.ID] = candidate
	}
}

type preparedLookupLabel struct {
	original  string
	exactKey  string
	searchKey string
	position  int
	matched   bool
}

func prepareLookupLabels(labels []string) []*preparedLookupLabel {
	prepared := make([]*preparedLookupLabel, 0, len(labels))
	seenExact := make(map[string]struct{}, len(labels))
	for _, label := range labels {
		trimmed := strings.TrimSpace(label)
		if trimmed == "" {
			continue
		}
		exactKey := strings.ToLower(trimmed)
		if _, exists := seenExact[exactKey]; exists {
			continue
		}
		seenExact[exactKey] = struct{}{}
		prepared = append(prepared, &preparedLookupLabel{
			original:  trimmed,
			exactKey:  exactKey,
			searchKey: normalizeLookupText(trimmed),
			position:  len(prepared),
		})
	}
	return prepared
}

func normalizeLookupText(raw string) string {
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

func exactRank(labelIndex int, food db.Food) float64 {
	return 1000 - float64(labelIndex*10) + nullableScore(food.FoodProb)
}

func fallbackRank(labelIndex int, normalizedLabel string, food db.Food) (float64, string, bool) {
	normalizedName := normalizeLookupText(food.Name)
	if normalizedLabel == "" || normalizedName == "" {
		return 0, "", false
	}

	tokenScore := overlapScore(normalizedLabel, normalizedName)
	switch {
	case normalizedName == normalizedLabel:
		return 900 - float64(labelIndex*10) + nullableScore(food.FoodProb), "normalized_name_exact", true
	case strings.HasPrefix(normalizedName, normalizedLabel):
		return 850 - float64(labelIndex*10) + nullableScore(food.FoodProb), "normalized_name_prefix", true
	case strings.Contains(normalizedName, normalizedLabel):
		return 800 - float64(labelIndex*10) + nullableScore(food.FoodProb), "normalized_name_contains", true
	case tokenScore >= 0.6:
		return 700 - float64(labelIndex*10) + tokenScore*100 + nullableScore(food.FoodProb), "normalized_token_overlap", true
	default:
		return 0, "", false
	}
}

func overlapScore(label, name string) float64 {
	labelTokens := strings.Fields(label)
	if len(labelTokens) == 0 {
		return 0
	}

	nameSet := make(map[string]struct{}, len(strings.Fields(name)))
	for _, token := range strings.Fields(name) {
		nameSet[token] = struct{}{}
	}

	matches := 0
	for _, token := range labelTokens {
		if _, exists := nameSet[token]; exists {
			matches++
		}
	}
	return float64(matches) / float64(len(labelTokens))
}

func nullableScore(value sql.NullFloat64) float64 {
	if !value.Valid {
		return 0
	}
	return value.Float64
}

func rankedLookupCandidates(items map[int32]FoodLookupCandidate, limit int) []FoodLookupCandidate {
	byNormalizedName := make(map[string]FoodLookupCandidate, len(items))
	for _, item := range items {
		key := normalizeLookupText(item.Food.Name)
		if key == "" {
			key = fmt.Sprintf("id:%d", item.Food.ID)
		}

		existing, exists := byNormalizedName[key]
		if !exists || item.RankScore > existing.RankScore || (item.RankScore == existing.RankScore && item.Food.ID < existing.Food.ID) {
			byNormalizedName[key] = item
		}
	}

	out := make([]FoodLookupCandidate, 0, len(byNormalizedName))
	for _, item := range byNormalizedName {
		out = append(out, item)
	}

	sort.Slice(out, func(i, j int) bool {
		if out[i].RankScore == out[j].RankScore {
			return out[i].Food.ID < out[j].Food.ID
		}
		return out[i].RankScore > out[j].RankScore
	})
	if len(out) > limit {
		out = out[:limit]
	}
	if out == nil {
		return []FoodLookupCandidate{}
	}
	return out
}
