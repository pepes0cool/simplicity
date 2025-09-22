package token

import "time"

type Maker interface {
	CreateToken(username string, duration time.Duration, role int32) (string, error)
	VerifyToken(token string) (*Payload, error)
}
