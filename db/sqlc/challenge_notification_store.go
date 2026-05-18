package db

import (
	"context"
	"time"
)

const listChallengesEndingBetween = `
SELECT id, slug, title, description, kind, visibility, starts_at, ends_at, is_active, created_by, created_at, updated_at
FROM challenges
WHERE is_active = TRUE
  AND ends_at > $1::timestamp
  AND ends_at <= $2::timestamp
ORDER BY ends_at ASC, id ASC
`

func (store *SQLStore) ListChallengesEndingBetween(ctx context.Context, start time.Time, end time.Time) ([]Challenge, error) {
	rows, err := store.db.QueryContext(ctx, listChallengesEndingBetween, start, end)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	items := []Challenge{}
	for rows.Next() {
		var item Challenge
		if err := rows.Scan(
			&item.ID,
			&item.Slug,
			&item.Title,
			&item.Description,
			&item.Kind,
			&item.Visibility,
			&item.StartsAt,
			&item.EndsAt,
			&item.IsActive,
			&item.CreatedBy,
			&item.CreatedAt,
			&item.UpdatedAt,
		); err != nil {
			return nil, err
		}
		items = append(items, item)
	}

	if err := rows.Err(); err != nil {
		return nil, err
	}
	return items, nil
}

const listChallengesEndedBetween = `
SELECT id, slug, title, description, kind, visibility, starts_at, ends_at, is_active, created_by, created_at, updated_at
FROM challenges
WHERE ends_at > $1::timestamp
  AND ends_at <= $2::timestamp
ORDER BY ends_at ASC, id ASC
`

func (store *SQLStore) ListChallengesEndedBetween(ctx context.Context, start time.Time, end time.Time) ([]Challenge, error) {
	rows, err := store.db.QueryContext(ctx, listChallengesEndedBetween, start, end)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	items := []Challenge{}
	for rows.Next() {
		var item Challenge
		if err := rows.Scan(
			&item.ID,
			&item.Slug,
			&item.Title,
			&item.Description,
			&item.Kind,
			&item.Visibility,
			&item.StartsAt,
			&item.EndsAt,
			&item.IsActive,
			&item.CreatedBy,
			&item.CreatedAt,
			&item.UpdatedAt,
		); err != nil {
			return nil, err
		}
		items = append(items, item)
	}

	if err := rows.Err(); err != nil {
		return nil, err
	}
	return items, nil
}

const listJoinedParticipantUserIDsByChallenge = `
SELECT user_id
FROM challenge_participants
WHERE challenge_id = $1
  AND status = 'JOINED'
ORDER BY user_id ASC
`

func (store *SQLStore) ListJoinedParticipantUserIDsByChallenge(ctx context.Context, challengeID int32) ([]int32, error) {
	rows, err := store.db.QueryContext(ctx, listJoinedParticipantUserIDsByChallenge, challengeID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	items := []int32{}
	for rows.Next() {
		var userID int32
		if err := rows.Scan(&userID); err != nil {
			return nil, err
		}
		items = append(items, userID)
	}

	if err := rows.Err(); err != nil {
		return nil, err
	}
	return items, nil
}

const listChallengeRecommendationUserIDs = `
SELECT u.id
FROM users AS u
LEFT JOIN user_settings AS us ON us.user_id = u.id
WHERE COALESCE(us.push_notifications_enabled, true) = true
  AND EXISTS (
      SELECT 1
      FROM device_push_tokens AS dpt
      WHERE dpt.user_id = u.id
        AND dpt.is_active = true
  )
  AND NOT EXISTS (
      SELECT 1
      FROM challenge_participants AS cp
      WHERE cp.challenge_id = $1
        AND cp.user_id = u.id
        AND cp.status = 'JOINED'
  )
ORDER BY u.id ASC
LIMIT $2
`

func (store *SQLStore) ListChallengeRecommendationUserIDs(ctx context.Context, challengeID int32, limit int32) ([]int32, error) {
	rows, err := store.db.QueryContext(ctx, listChallengeRecommendationUserIDs, challengeID, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	items := []int32{}
	for rows.Next() {
		var userID int32
		if err := rows.Scan(&userID); err != nil {
			return nil, err
		}
		items = append(items, userID)
	}

	if err := rows.Err(); err != nil {
		return nil, err
	}
	return items, nil
}
