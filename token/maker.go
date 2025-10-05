package token

import (
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"time"
)

type Maker interface {
	CreateToken(email string, duration time.Duration, role db.UserRole) (string, error)
	VerifyToken(token string) (*Payload, error)
}
