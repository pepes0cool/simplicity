package token

import (
	"database/sql"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"time"
)

type UserPayload struct {
	ID          int32          `json:"id"`
	FirstName   string         `json:"first_name"`
	LastName    string         `json:"last_name"`
	Email       string         `json:"email"`
	Gender      string         `json:"gender"`
	DateOfBirth time.Time      `json:"date_of_birth"`
	HeightCm    float64        `json:"height_cm"`
	WeightKg    float64        `json:"weight_kg"`
	Role        db.UserRole    `json:"role"`
	Goals       []db.UserGoal  `json:"goals"`
	ActiveType  db.ActiveType  `json:"active_type"`
	Location    sql.NullString `json:"location"`
	CreatedAt   sql.NullTime   `json:"created_at"`
	UpdatedAt   sql.NullTime   `json:"updated_at"`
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
		Location:    user.Location,
		CreatedAt:   user.CreatedAt,
		UpdatedAt:   user.UpdatedAt,
	}
}

type Maker interface {
	CreateToken(user UserPayload, duration time.Duration) (string, error)
	VerifyToken(token string) (*Payload, error)
	CreateRefreshToken(duration time.Duration, userID int32) (string, *RefreshPayload, error)
	VerifyRefreshToken(token string) (*RefreshPayload, error)
}
