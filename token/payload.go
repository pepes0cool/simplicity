package token

import (
	"errors"
	"time"

	uuid "github.com/google/uuid"
)

var ErrExpiredToken = errors.New("token has expired")
var ErrInvalidToken = errors.New("token is invalid")

type Payload struct {
	ID        uuid.UUID   `json:"id"`
	User      UserPayload `json:"user"`
	IssuedAt  time.Time   `json:"issued_at"`
	ExpiredAt time.Time   `json:"expired_at"`
	Jti       string      `json:"jti"`
}

func newPayload(user UserPayload, duration time.Duration) (*Payload, error) {
	tokenID, err := uuid.NewRandom()
	if err != nil {
		return nil, err
	}
	payload := &Payload{
		ID:        tokenID,
		User:      user,
		IssuedAt:  time.Now(),
		ExpiredAt: time.Now().Add(duration),
	}
	return payload, nil
}

func (payload *Payload) Valid() error {
	if time.Now().After(payload.ExpiredAt) {
		return ErrExpiredToken
	}
	return nil
}

type RefreshPayload struct {
	JTI       uuid.UUID `json:"jti"`
	IssuedAt  time.Time `json:"iat"`
	ExpiredAt time.Time `json:"exp"`
	UserID    int32     `json:"user_id"`
}

func NewRefreshPayload(duration time.Duration, userID int32) *RefreshPayload {
	return &RefreshPayload{
		JTI:       uuid.New(),
		IssuedAt:  time.Now(),
		ExpiredAt: time.Now().Add(duration),
		UserID:    userID,
	}
}
