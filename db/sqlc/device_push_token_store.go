package db

import "context"

const listActiveDevicePushTokensByUser = `
SELECT id, user_id, platform, push_token, device_id, app_version, is_active, last_seen_at, created_at, updated_at
FROM device_push_tokens
WHERE user_id = $1
  AND is_active = true
ORDER BY last_seen_at DESC, id DESC
`

func (store *SQLStore) ListActiveDevicePushTokensByUser(ctx context.Context, userID int32) ([]DevicePushToken, error) {
	rows, err := store.db.QueryContext(ctx, listActiveDevicePushTokensByUser, userID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	items := make([]DevicePushToken, 0)
	for rows.Next() {
		var item DevicePushToken
		if err := rows.Scan(
			&item.ID,
			&item.UserID,
			&item.Platform,
			&item.PushToken,
			&item.DeviceID,
			&item.AppVersion,
			&item.IsActive,
			&item.LastSeenAt,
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
