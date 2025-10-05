package api

import (
	"database/sql"
	"errors"
	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/util"
	"net/http"
	"time"
)

type ResponseAPI struct {
	Success bool                   `json:"success"`
	Message string                 `json:"message,omitempty"`
	Data    map[string]interface{} `json:"data"`
}
type CreateUserRequest struct {
	FirstName   string        `json:"first_name" binding:"required"`
	LastName    string        `json:"last_name" binding:"required"`
	Email       string        `json:"email" binding:"required,email_validation"`
	Password    string        `json:"password" binding:"required,min=8"`
	Gender      string        `json:"gender" binding:"required"`
	DateOfBirth time.Time     `json:"date_of_birth" binding:"required"`
	HeightCm    float64       `json:"height_cm" binding:"required"`
	WeightKg    float64       `json:"weight_kg" binding:"required"`
	Role        db.UserRole   `json:"role" binding:"required"`
	Goals       []db.UserGoal `json:"goals" binding:"required"`
	ActiveType  db.ActiveType `json:"active_type" binding:"required"`
	Location    string        `json:"location"`
}

type UserResponse struct {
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
}

func NewUserResponse(user db.User) UserResponse {
	return UserResponse{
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
	}
}
func (server *Server) RegisterUser(ctx *gin.Context) {
	var createUserReq CreateUserRequest
	err := ctx.ShouldBindJSON(&createUserReq)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	_, err = server.store.GetUserByMail(ctx, createUserReq.Email)
	if err == nil && !errors.Is(err, sql.ErrNoRows) {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "user with this email already exists"})
		return
	}
	if !util.IsValidActiveType(createUserReq.ActiveType) {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "invalid active type"})
		return
	}
	if !util.IsValidGoal(createUserReq.Goals) {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "invalid goals"})
		return
	}
	password, err := util.HashPassword(createUserReq.Password)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "error hashing password"})
		return
	}
	user, err := server.store.CreateUser(ctx, db.CreateUserParams{
		FirstName:    createUserReq.FirstName,
		LastName:     createUserReq.LastName,
		Email:        createUserReq.Email,
		PasswordHash: password,
		Gender:       createUserReq.Gender,
		DateOfBirth:  createUserReq.DateOfBirth,
		HeightCm:     createUserReq.HeightCm,
		WeightKg:     createUserReq.WeightKg,
		Role:         db.UserRoleUSER,
		Goals:        createUserReq.Goals,
		ActiveType:   createUserReq.ActiveType,
		Location:     sql.NullString{String: createUserReq.Location, Valid: true},
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Cannot create user"})
		return
	}
	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "User created",
		Data: map[string]interface{}{
			"user": NewUserResponse(user),
		},
	})
}

type UserLoginRequest struct {
	Email    string `json:"email" binding:"required,email"`
	Password string `json:"password" binding:"required,min=6"`
}

func (server *Server) LoginUser(ctx *gin.Context) {
	var loginUserReq UserLoginRequest
	err := ctx.ShouldBindJSON(&loginUserReq)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	user, err := server.store.GetUserByMail(ctx, loginUserReq.Email)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, gin.H{"error": "Wrong Email or Password"})
		return
	}
	err = util.CheckPassword(loginUserReq.Password, user.PasswordHash)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, gin.H{"error": "Wrong Email or Password"})
		return
	}

	token, err := server.tokenMaker.CreateToken(user.Email, server.config.AccessTokenDuration, user.Role)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Cannot create token"})
		return
	}
	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Logged in successfully",
		Data: map[string]interface{}{
			"token": token,
		},
	})

}
