package token

import (
	"database/sql"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"time"
)

type UserPayload struct {
	ID          int32         `json:"id"`
	FirstName   string        `json:"first_name"`
	LastName    string        `json:"last_name"`
	Email       string        `json:"email"`
	Gender      string        `json:"gender"`
	DateOfBirth time.Time     `json:"date_of_birth"`
	HeightCm    float64       `json:"height_cm"`
	WeightKg    float64       `json:"weight_kg"`
	Role        db.UserRole   `json:"role"`
	Goals       []db.UserGoal `json:"goals"`
	ActiveType  db.ActiveType `json:"active_type"`
	CreatedAt   sql.NullTime  `json:"created_at"`
	UpdatedAt   sql.NullTime  `json:"updated_at"`
}

func NewUserPayload(user db.User) UserPayload {
	return UserPayload{
		ID:          user.ID,
		FirstName:   user.FirstName,
		LastName:    user.LastName,
		Email:       user.Email,
		Gender:      user.Gender,
		DateOfBirth: user.DateOfBirth,
		HeightCm:    user.HeightCm,
		WeightKg:    user.WeightKg,
		Role:        user.Role,
		Goals:       user.Goals,
		ActiveType:  user.ActiveType,
		CreatedAt:   user.CreatedAt,
		UpdatedAt:   user.UpdatedAt,
	}
}

func (u UserPayload) ToDBUser() db.User {
	return db.User{
		ID:          u.ID,
		FirstName:   u.FirstName,
		LastName:    u.LastName,
		Email:       u.Email,
		Gender:      u.Gender,
		DateOfBirth: u.DateOfBirth,
		HeightCm:    u.HeightCm,
		WeightKg:    u.WeightKg,
		Role:        u.Role,
		Goals:       u.Goals,
		ActiveType:  u.ActiveType,
		CreatedAt:   u.CreatedAt,
		UpdatedAt:   u.UpdatedAt,
	}
}

type Maker interface {
	CreateToken(user UserPayload, duration time.Duration) (string, error)
	VerifyToken(token string) (*Payload, error)
	CreateRefreshToken(duration time.Duration, userID int32) (string, *RefreshPayload, error)
	VerifyRefreshToken(token string) (*RefreshPayload, error)
}
