package api

import (
	"database/sql"
	"time"

	db "github.com/pepes0cool/simplicity/db/sqlc"
)

const rejectedConnectionResendCooldown = 24 * time.Hour

func rejectedConnectionResendCooldownSeconds() int32 {
	return int32(rejectedConnectionResendCooldown / time.Second)
}

func rejectedConnectionRetryAt(conn db.UserConnection) (time.Time, bool) {
	if conn.UpdatedAt.Valid {
		return conn.UpdatedAt.Time.Add(rejectedConnectionResendCooldown), true
	}
	if conn.CreatedAt.Valid {
		return conn.CreatedAt.Time.Add(rejectedConnectionResendCooldown), true
	}
	return time.Time{}, false
}

func rejectedConnectionRetryAtFromNullTime(rejectedAt sql.NullTime) (time.Time, bool) {
	if !rejectedAt.Valid {
		return time.Time{}, false
	}
	return rejectedAt.Time.Add(rejectedConnectionResendCooldown), true
}

func rejectedConnectionCooldownRemaining(conn db.UserConnection, now time.Time) (time.Time, int64, bool) {
	retryAt, ok := rejectedConnectionRetryAt(conn)
	if !ok {
		return time.Time{}, 0, false
	}

	remaining := retryAt.Sub(now)
	if remaining <= 0 {
		return retryAt, 0, false
	}

	remainingSeconds := int64((remaining + time.Second - 1) / time.Second)
	return retryAt, remainingSeconds, true
}
