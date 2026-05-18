package db

import "context"

const listActiveDevicePushTokensByUser = `
SELECT dpt.id, dpt.user_id, dpt.platform, dpt.push_token, dpt.device_id, dpt.app_version, dpt.is_active, dpt.last_seen_at, dpt.created_at, dpt.updated_at
FROM device_push_tokens AS dpt
LEFT JOIN user_settings AS us ON us.user_id = dpt.user_id
WHERE dpt.user_id = $1
  AND dpt.is_active = true
  AND COALESCE(us.push_notifications_enabled, true) = true
ORDER BY dpt.last_seen_at DESC, dpt.id DESC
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
