package api

//
//import (
//	"context"
//	"database/sql"
//	"encoding/json"
//	"fmt"
//	"io"
//	"net/http"
//	"time"
//
//	"github.com/gin-gonic/gin"
//	db "github.com/pepes0cool/simplicity/db/sqlc"
//	token2 "github.com/pepes0cool/simplicity/token"
//	"github.com/pepes0cool/simplicity/util"
//	"golang.org/x/oauth2"
//	"golang.org/x/oauth2/google"
//)
//
//func (server *Server) googleConfig() *oauth2.Config {
//	return &oauth2.Config{
//		ClientID:     server.config.GoogleClientID,
//		ClientSecret: server.config.GoogleClientSecret,
//		Endpoint:     google.Endpoint,
//		RedirectURL:  server.config.GoogleRedirectURL,
//		Scopes: []string{"https://www.googleapis.com/auth/userinfo.email",
//			"https://www.googleapis.com/auth/userinfo.profile"},
//	}
//}
//
//// GoogleLogin GET /auth/google/login
//func (server *Server) GoogleLogin(c *gin.Context) {
//	url := server.googleConfig().AuthCodeURL("state-token", oauth2.AccessTypeOffline)
//	c.Redirect(http.StatusTemporaryRedirect, url)
//}
//
//type GoogleUser struct {
//	ID            string `json:"id"`
//	Email         string `json:"email"`
//	VerifiedEmail bool   `json:"verified_email"`
//	Name          string `json:"name"`
//	GivenName     string `json:"given_name"`
//	FamilyName    string `json:"family_name"`
//	Picture       string `json:"picture"`
//}
//
//// GoogleCallback GET /auth/google/callback
//func (server *Server) GoogleCallback(c *gin.Context) {
//	code := c.Query("code")
//	googleConfig := server.googleConfig()
//
//	// Exchange code for token
//	token, err := googleConfig.Exchange(context.Background(), code)
//	if err != nil {
//		c.JSON(http.StatusBadRequest, gin.H{"error": "Failed to exchange token with Google"})
//		return
//	}
//
//	resp, err := http.Get("https://www.googleapis.com/oauth2/v2/userinfo?access_token=" + token.AccessToken)
//	if err != nil {
//		c.JSON(http.StatusBadRequest, gin.H{"error": "Failed to get user info from Google"})
//		return
//	}
//	defer resp.Body.Close()
//
//	content, err := io.ReadAll(resp.Body)
//	if err != nil {
//		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to read Google response"})
//		return
//	}
//
//	var googleUser GoogleUser
//	if err := json.Unmarshal(content, &googleUser); err != nil {
//		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to parse Google user data"})
//		return
//	}
//
//	user, err := server.store.GetUserByMail(c, googleUser.Email)
//
//	if err == sql.ErrNoRows {
//		c.JSON(http.StatusAccepted, gin.H{
//			"success": false,
//			"message": "User not registered. Please complete registration.",
//			"data": gin.H{
//				"is_registered": false,
//				"email":         googleUser.Email,
//				"first_name":    googleUser.GivenName,
//				"last_name":     googleUser.FamilyName,
//				"google_token":  token.AccessToken,
//			},
//		})
//		return
//	} else if err != nil {
//		c.JSON(http.StatusInternalServerError, errorResponse(err))
//		return
//	}
//
//	accessToken, err := server.tokenMaker.CreateToken(token2.NewUserPayload(user), server.config.AccessTokenDuration)
//	if err != nil {
//		c.JSON(http.StatusInternalServerError, gin.H{"error": "Cannot create access token"})
//		return
//	}
//
//	refreshToken, _, err := server.tokenMaker.CreateRefreshToken(server.config.RefreshTokenDuration, user.ID)
//	if err != nil {
//		c.JSON(http.StatusInternalServerError, gin.H{"error": "Cannot create refresh token"})
//		return
//	}
//
//	c.JSON(http.StatusOK, ResponseAPI{
//		Success: true,
//		Message: "Logged in with Google successfully",
//		Data: map[string]interface{}{
//			"token":         accessToken,
//			"refresh_token": refreshToken,
//			"user":          NewUserResponse(user),
//		},
//	})
//}
//
//type CreateUserGoogleRequest struct {
//	FirstName   string        `json:"first_name" binding:"required"`
//	LastName    string        `json:"last_name" binding:"required"`
//	Email       string        `json:"email" binding:"required,email"`
//	GoogleToken string        `json:"google_token" binding:"required"`
//	Gender      string        `json:"gender" binding:"required"`
//	DateOfBirth time.Time     `json:"date_of_birth" binding:"required"`
//	HeightCm    float64       `json:"height_cm" binding:"required"`
//	WeightKg    float64       `json:"weight_kg" binding:"required"`
//	Role        db.UserRole   `json:"role" binding:"required"`
//	Goals       []db.UserGoal `json:"goals" binding:"required"`
//	ActiveType  db.ActiveType `json:"active_type" binding:"required"`
//	Location    string        `json:"location"`
//}
