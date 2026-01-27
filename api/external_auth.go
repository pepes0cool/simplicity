package api

import (
	"context"
	"database/sql"
	"encoding/json"
	"github.com/pepes0cool/simplicity/util"
	"io"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	token2 "github.com/pepes0cool/simplicity/token"
	"golang.org/x/oauth2"
	"golang.org/x/oauth2/google"
)

func (server *Server) googleConfig() *oauth2.Config {
	return &oauth2.Config{
		ClientID:     server.util.config.GoogleClientID,
		ClientSecret: server.util.config.GoogleClientSecret,
		Endpoint:     google.Endpoint,
		RedirectURL:  server.util.config.GoogleRedirectURL,
		Scopes: []string{
			"openid",
			"email",
			"profile",
		},
	}
}

// GoogleLogin GET /auth/google/login
func (server *Server) GoogleLogin(c *gin.Context) {
	state := util.RandomString(32)
	c.SetCookie("google_oauth_state", state, 600, "/", "", true, true)
	url := server.googleConfig().AuthCodeURL(state, oauth2.AccessTypeOffline)
	c.Redirect(http.StatusTemporaryRedirect, url)
}

type GoogleUser struct {
	ID            string `json:"id"`
	Email         string `json:"email"`
	VerifiedEmail bool   `json:"verified_email"`
	Name          string `json:"name"`
	GivenName     string `json:"given_name"`
	FamilyName    string `json:"family_name"`
	Picture       string `json:"picture"`
}

// GoogleCallback GET /auth/google/callback
func (server *Server) GoogleCallback(c *gin.Context) {
	state := c.Query("state")
	code := c.Query("code")
	cookieState, err := c.Cookie("google_oauth_state")
	if err != nil || cookieState != state {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "invalid oauth state"})
		return
	}
	googleConfig := server.googleConfig()

	// Exchange code for token
	token, err := googleConfig.Exchange(context.Background(), code)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Failed to exchange token with Google"})
		return
	}
	client := &http.Client{Timeout: 5 * time.Second}
	resp, err := client.Get(
		"https://www.googleapis.com/oauth2/v2/userinfo?access_token=" + token.AccessToken,
	)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Failed to get user info from Google"})
		return
	}
	defer resp.Body.Close()
	body, err := io.ReadAll(resp.Body)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to read Google response"})
		return
	}

	var googleUser GoogleUser
	err = json.Unmarshal(body, &googleUser)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "invalid google response"})
		return
	}
	if !googleUser.VerifiedEmail {
		c.JSON(http.StatusUnauthorized, gin.H{
			"error": "google email not verified",
		})
		return
	}

	user, err := server.store.GetUserByMail(c, googleUser.Email)

	if err == sql.ErrNoRows {
		signupToken, err := token2.CreateGoogleSignupToken(
			server.util.config.TokenSymmetricKey,
			googleUser.Email,
			googleUser.ID,
			googleUser.GivenName,
			googleUser.FamilyName,
			10*time.Minute,
		)
		if err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "cannot create signup token"})
			return
		}

		c.JSON(http.StatusAccepted, gin.H{
			"success": false,
			"message": "complete registration",
			"data": gin.H{
				"signup_token": signupToken,
				"email":        googleUser.Email,
				"first_name":   googleUser.GivenName,
				"last_name":    googleUser.FamilyName,
			},
		})
		return
	} else if err != nil {
		c.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	accessToken, err := server.tokenMaker.CreateToken(token2.NewUserPayload(user), server.util.config.AccessTokenDuration)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Cannot create access token"})
		return
	}

	refreshToken, _, err := server.tokenMaker.CreateRefreshToken(server.util.config.RefreshTokenDuration, user.ID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Cannot create refresh token"})
		return
	}

	c.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Logged in with Google successfully",
		Data: map[string]interface{}{
			"token":         accessToken,
			"refresh_token": refreshToken,
			"user":          NewUserResponse(user),
		},
	})
}

type CreateUserGoogleRequest struct {
	SignupToken string        `json:"signup_token" binding:"required"`
	Gender      string        `json:"gender" binding:"required"`
	DateOfBirth time.Time     `json:"date_of_birth" binding:"required"`
	HeightCm    float64       `json:"height_cm" binding:"required"`
	WeightKg    float64       `json:"weight_kg" binding:"required"`
	Goals       []db.UserGoal `json:"goals" binding:"required"`
	ActiveType  db.ActiveType `json:"active_type" binding:"required"`
	Location    string        `json:"location"`
}

func (server *Server) CreateUserGoogle(c *gin.Context) {
	var req CreateUserGoogleRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}
	claims, err := token2.VerifyGoogleSignupToken(
		server.util.config.TokenSymmetricKey,
		req.SignupToken,
	)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}
	email := claims.Email
	//googleID := claims.GoogleID
	activeType, err := util.NormalizeActiveType(req.ActiveType)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}
	goals, err := util.NormalizeGoals(req.Goals)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
	}
	user, err := server.store.CreateUser(c, db.CreateUserParams{
		Email:       email,
		FirstName:   claims.FirstName,
		LastName:    claims.LastName,
		Gender:      req.Gender,
		DateOfBirth: req.DateOfBirth,
		HeightCm:    req.HeightCm,
		WeightKg:    req.WeightKg,
		Role:        db.UserRoleUSER,
		Goals:       goals,
		ActiveType:  activeType,
		Location:    sql.NullString{String: req.Location, Valid: true},
	})
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"message": "cannot create user", "error": err.Error()})
		return
	}
	c.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "User created with Google successfully",
		Data: map[string]interface{}{
			"user": NewUserResponse(user),
		},
	})
}
