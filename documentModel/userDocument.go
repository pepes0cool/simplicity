package documentModel

import (
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"time"
)

// TokenData represents the token returned during login.
type TokenData struct {
	Token string `json:"token" example:"v2.local.YoctVMZSL02NHH1hQMD8llI91VDvz6pUIffLSc2hONQIhCcQzaxGtCYWr_HvvDXe0KfVzEW5LJ4tcQnvi5RijvwpKUQOZ9LuxFOU-LkSWMW4gvPJ6_LiiZj0HFR7rmqu3jXAKgOnfJPXK-gHdw3jO5Uo7hu34fUPccivvXoSpyqgt-uKL32wev8kI-iJcj8gg5saHj_8EiNeHejrN3rMF7eTinPLt51Y35mggvftma0YxF4FH_lzmjmvp8ghza5lamI-w2aMXct9HzZp9Ujd0nN2wBaP6RGaZ_6W9pFjnDyZ.bnVsbA"` // Example Paseto
}

// LoginResponse represents a successful login API response.
type LoginResponse struct {
	Success bool      `json:"success" example:"true"`                   // Example success status
	Message string    `json:"message" example:"Logged in successfully"` // Example response message
	Data    TokenData `json:"data"`                                     // Data contains the TokenData structure
}

// ErrorAuth represents an error response returned by the login API.
type ErrorAuth struct {
	Error string `json:"error" example:"Wrong Email or Password"` // Error message
}

// ErrorUnauthorized Unauthorized.
type ErrorUnauthorized struct {
	Error string `json:"error" example:"You need to be logged in"` // Error message
}

// ErrorToken represents an error with the token maker.
type ErrorToken struct {
	Error string `json:"error" example:"Cannot Create Token"` // Error message
}

// ErrorEmailExist represents email duplication.
type ErrorEmailExist struct {
	Error string `json:"error" example:"user with this email already exists"`
}

// ErrorActiveType represents error with the active type in request
type ErrorActiveType struct {
	Error string `json:"error" example:"invalid active type"`
}

// ErrorUserGoal represents error with the user goal in request
type ErrorUserGoal struct {
	Error string `json:"error" example:"invalid goals"`
}

// ErrorHash represents error with hashing password
type ErrorHash struct {
	Error string `json:"error" example:"invalid goals"`
}

// ErrorGoal represents error within the server
type ErrorGoal struct {
	Error string `json:"error" example:"invalid goals"`
}

// ErrorServer represents error within the server
type ErrorServer struct {
	Error string `json:"error" example:"Server error"`
}

// ErrorBadRequest represents error with the request
type ErrorBadRequest struct {
	Error string `json:"error" example:"bad request"`
}
type RegisterUserResponse struct {
	FirstName   string   `json:"first_name" example:"John"`
	LastName    string   `json:"last_name" example:"Doe"`
	Email       string   `json:"email" example:"john.doe@example.com"`
	Gender      string   `json:"gender" example:"male"`
	DateOfBirth string   `json:"date_of_birth" example:"1990-01-01"`
	HeightCm    float64  `json:"height_cm" example:"180.5"`
	WeightKg    float64  `json:"weight_kg" example:"70"`
	Role        string   `json:"role" example:"user"`
	Goals       []string `json:"goals" example:"[\"Lose Weight\", \"Build Muscle\"]"`
	ActiveType  string   `json:"active_type" example:"Active"`
	Location    string   `json:"location" example:"New York"`
}

// RegisterResponse represents a successful login API response.
type RegisterResponse struct {
	Success bool                 `json:"success" example:"true"`                   // Example success status
	Message string               `json:"message" example:"Logged in successfully"` // Example response message
	Data    RegisterUserResponse `json:"data"`                                     // Data contains the RegisterUserResponse structure
}

type UserPayload struct {
	ID          int32         `json:"id" example:"1"`
	FirstName   string        `json:"first_name" example:"John"`
	LastName    string        `json:"last_name" example:"Doe"`
	Email       string        `json:"email" example:"john.doe@example.com"`
	Gender      string        `json:"gender" example:"male"`
	DateOfBirth time.Time     `json:"date_of_birth" example:"1990-01-01T00:00:00Z"`
	HeightCm    float64       `json:"height_cm" example:"180.5"`
	WeightKg    float64       `json:"weight_kg" example:"75.5"`
	Role        db.UserRole   `json:"role" example:"USER"`
	Goals       []db.UserGoal `json:"goals" example:"[\"Lose weight\", \"Get fit\"]"`
	ActiveType  db.ActiveType `json:"active_type" example:"ACTIVE"`
	Location    string        `json:"location,omitempty" example:"New York"`
	CreatedAt   string        `json:"created_at,omitempty" example:"2023-01-01T12:00:00Z"`
	UpdatedAt   string        `json:"updated_at,omitempty" example:"2023-01-15T15:00:00Z"`
}

type ErrorNotFound struct {
	Error string `json:"error" example:"object not found"`
}
