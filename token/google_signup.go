package token

import (
	"time"

	"github.com/golang-jwt/jwt/v5"
)

type GoogleSignupClaims struct {
	Email     string `json:"email"`
	GoogleID  string `json:"google_id"`
	FirstName string `json:"first_name"`
	LastName  string `json:"last_name"`
	jwt.RegisteredClaims
}

func CreateGoogleSignupToken(secret string, email string, googleID string, first_name string, last_name string, duration time.Duration) (string, error) {
	claims := GoogleSignupClaims{
		Email:     email,
		GoogleID:  googleID,
		FirstName: first_name,
		LastName:  last_name,
		RegisteredClaims: jwt.RegisteredClaims{
			ExpiresAt: jwt.NewNumericDate(time.Now().Add(duration)),
			IssuedAt:  jwt.NewNumericDate(time.Now()),
		},
	}

	token := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)
	return token.SignedString([]byte(secret))
}

func VerifyGoogleSignupToken(secret string, tokenStr string) (*GoogleSignupClaims, error) {
	token, err := jwt.ParseWithClaims(
		tokenStr,
		&GoogleSignupClaims{},
		func(token *jwt.Token) (interface{}, error) {
			return []byte(secret), nil
		},
	)

	if err != nil {
		return nil, err
	}

	claims, ok := token.Claims.(*GoogleSignupClaims)
	if !ok || !token.Valid {
		return nil, ErrInvalidToken
	}

	return claims, nil
}
