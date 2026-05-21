package api

import (
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"net/http"
	"strconv"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	token2 "github.com/pepes0cool/simplicity/token"
	"github.com/pepes0cool/simplicity/util"
	"github.com/redis/go-redis/v9"
)

type ResponseAPI struct {
	Success bool                   `json:"success"`
	Message string                 `json:"message,omitempty"`
	Data    map[string]interface{} `json:"data"`
}
type CheckEmailRequest struct {
	Email string `json:"email" binding:"required,email"`
}

func (server *Server) CheckEmailAvailability(ctx *gin.Context) {
	var req CheckEmailRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	_, err := server.store.GetUserByMail(ctx, req.Email)
	if err != nil && !errors.Is(err, sql.ErrNoRows) {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	} else if err == nil {
		writeCatalogError(ctx, http.StatusConflict, "SIGNUP_EMAIL_ALREADY_REGISTERED", "This email is already registered.", withField("email"))
		return
	}

	ctx.JSON(http.StatusOK, gin.H{
		"success": true,
		"message": "Email is available",
	})
}

type CreateUserRequest struct {
	FirstName   string        `json:"first_name" binding:"required" example:"John"`
	LastName    string        `json:"last_name" binding:"required" example:"Doe"`
	Email       string        `json:"email" binding:"required,email" example:"john.doe@example.com"`
	Password    string        `json:"password" binding:"required,min=8" example:"password123"`
	Gender      string        `json:"gender" binding:"required" example:"male"`
	DateOfBirth time.Time     `json:"date_of_birth" binding:"required" example:"1990-01-01" time_format:"2006-01-02"`
	HeightCm    float64       `json:"height_cm" binding:"required" example:"180.5"`
	WeightKg    float64       `json:"weight_kg" binding:"required" example:"70.0"`
	Goals       []db.UserGoal `json:"goals" binding:"required" example:"[\"WEIGHT_LOSS\", \"MUSCLE_GAIN\"]"`
	ActiveType  db.ActiveType `json:"active_type" binding:"required" example:"VERY_ACTIVE"`
}

type RegistrationCache struct {
	OTP      string            `json:"otp"`
	UserData CreateUserRequest `json:"user_data"`
}

func (server *Server) RequestOTP(ctx *gin.Context) {
	var req CreateUserRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	_, err := server.store.GetUserByMail(ctx, req.Email)
	if err == nil {
		writeCatalogError(ctx, http.StatusConflict, "SIGNUP_EMAIL_ALREADY_REGISTERED", "This email is already registered.", withField("email"))
		return
	}
	if err != nil && !errors.Is(err, sql.ErrNoRows) {
		writeCatalogError(ctx, http.StatusInternalServerError, "SIGNUP_OTP_SEND_FAILED", "Unable to send the verification code right now.", withRetryable(true))
		return
	}

	normalizeActiveType, err := util.NormalizeActiveType(req.ActiveType)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	normalizeGoals, err := util.NormalizeGoals(req.Goals)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	req.ActiveType = normalizeActiveType
	req.Goals = normalizeGoals

	hashedPassword, err := util.HashPassword(req.Password)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "SIGNUP_ACCOUNT_CREATION_FAILED", "Unable to create your account right now.", withRetryable(true))
		return
	}
	req.Password = hashedPassword

	otp := util.RandomOTP()

	cacheData := RegistrationCache{
		OTP:      otp,
		UserData: req,
	}
	jsonData, err := json.Marshal(cacheData)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	redisKey := fmt.Sprintf("signup_otp:%s", req.Email)
	err = server.Cloud.redis.Set(ctx, redisKey, jsonData, 10*time.Minute).Err()
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "SIGNUP_OTP_SEND_FAILED", "Unable to send the verification code right now.", withRetryable(true))
		return
	}

	if err := server.sendSignupOTPEmail(req.FirstName, req.Email, otp); err != nil {
		server.Cloud.redis.Del(ctx, redisKey)
		writeCatalogError(ctx, http.StatusInternalServerError, "SIGNUP_OTP_SEND_FAILED", "Unable to send the verification code right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "OTP sent to your email. Please verify to complete registration.",
	})
}

type VerifyOTPRequest struct {
	Email string `json:"email" binding:"required,email"`
	OTP   string `json:"otp" binding:"required,len=6"`
}

func (server *Server) VerifyOTP(ctx *gin.Context) {
	var req VerifyOTPRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	redisKey := fmt.Sprintf("signup_otp:%s", req.Email)
	val, err := server.Cloud.redis.Get(ctx, redisKey).Result()
	if errors.Is(err, redis.Nil) {
		writeCatalogError(ctx, http.StatusUnauthorized, "OTP_EXPIRED", "Verification code has expired.", withField("otp"))
		return
	} else if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	var cachedData RegistrationCache
	if err := json.Unmarshal([]byte(val), &cachedData); err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "SIGNUP_ACCOUNT_CREATION_FAILED", "Unable to create your account right now.", withRetryable(true))
		return
	}
	if cachedData.OTP != req.OTP {
		writeCatalogError(ctx, http.StatusUnauthorized, "OTP_INVALID", "Verification code is invalid.", withField("otp"))
		return
	}

	userData := cachedData.UserData
	user, err := server.store.CreateUser(ctx, db.CreateUserParams{
		FirstName:    userData.FirstName,
		LastName:     userData.LastName,
		Email:        userData.Email,
		PasswordHash: userData.Password,
		Gender:       userData.Gender,
		DateOfBirth:  userData.DateOfBirth,
		HeightCm:     userData.HeightCm,
		WeightKg:     userData.WeightKg,
		Role:         db.UserRoleUSER,
		Goals:        userData.Goals,
		ActiveType:   userData.ActiveType,
	})

	if err != nil {
		if isUniqueViolation(err) {
			server.Cloud.redis.Del(ctx, redisKey)
			writeCatalogError(ctx, http.StatusConflict, "SIGNUP_EMAIL_ALREADY_REGISTERED", "This email is already registered.", withField("email"))
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "SIGNUP_ACCOUNT_CREATION_FAILED", "Unable to create your account right now.", withRetryable(true))
		return
	}

	server.Cloud.redis.Del(ctx, redisKey)
	if _, err := server.recordUserBodyMetricIfChanged(ctx, user.ID, user.HeightCm, user.WeightKg, "signup"); err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "SIGNUP_ACCOUNT_CREATION_FAILED", "Unable to create your account right now.", withRetryable(true))
		return
	}
	server.notifyWelcomeUser(ctx, user)

	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "User created successfully",
		Data: map[string]interface{}{
			"user": NewUserResponse(user),
		},
	})
}

type PasswordResetOTPRequest struct {
	Email string `json:"email" binding:"required,email"`
}

type ResetPasswordRequest struct {
	Email       string `json:"email" binding:"required,email"`
	OTP         string `json:"otp" binding:"required,len=6"`
	NewPassword string `json:"new_password" binding:"required,min=8"`
}

const passwordResetSuccessMessage = "If an account exists for that email, we sent a reset code."

func (server *Server) RequestPasswordResetOTP(ctx *gin.Context) {
	var req PasswordResetOTPRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	user, err := server.store.GetUserByMail(ctx, req.Email)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Message: passwordResetSuccessMessage})
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "PASSWORD_RESET_SEND_FAILED", "Unable to send the reset code right now.", withRetryable(true))
		return
	}

	otp := util.RandomOTP()
	redisKey := fmt.Sprintf("password_reset_otp:%s", req.Email)
	if err := server.Cloud.redis.Set(ctx, redisKey, otp, 10*time.Minute).Err(); err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "PASSWORD_RESET_SEND_FAILED", "Unable to send the reset code right now.", withRetryable(true))
		return
	}

	if err := server.sendPasswordResetOTPEmail(user.FirstName, user.Email, otp); err != nil {
		server.Cloud.redis.Del(ctx, redisKey)
		writeCatalogError(ctx, http.StatusInternalServerError, "PASSWORD_RESET_SEND_FAILED", "Unable to send the reset code right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Message: passwordResetSuccessMessage})
}

func (server *Server) ResetPassword(ctx *gin.Context) {
	var req ResetPasswordRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	redisKey := fmt.Sprintf("password_reset_otp:%s", req.Email)
	storedOTP, err := server.Cloud.redis.Get(ctx, redisKey).Result()
	if errors.Is(err, redis.Nil) {
		writeCatalogError(ctx, http.StatusUnauthorized, "OTP_EXPIRED", "Verification code has expired.", withField("otp"))
		return
	} else if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "PASSWORD_RESET_FAILED", "Unable to reset your password right now.", withRetryable(true))
		return
	}
	if storedOTP != req.OTP {
		writeCatalogError(ctx, http.StatusUnauthorized, "OTP_INVALID", "Verification code is invalid.", withField("otp"))
		return
	}

	user, err := server.store.GetUserByMail(ctx, req.Email)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			server.Cloud.redis.Del(ctx, redisKey)
			writeCatalogError(ctx, http.StatusUnauthorized, "PASSWORD_RESET_INVALID", "Unable to reset your password with this code.", withField("email"))
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "PASSWORD_RESET_FAILED", "Unable to reset your password right now.", withRetryable(true))
		return
	}

	hashedPassword, err := util.HashPassword(req.NewPassword)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "PASSWORD_RESET_FAILED", "Unable to reset your password right now.", withRetryable(true))
		return
	}
	if err := server.store.UpdateUserPassword(ctx, db.UpdateUserPasswordParams{
		ID:           user.ID,
		PasswordHash: hashedPassword,
	}); err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "PASSWORD_RESET_FAILED", "Unable to reset your password right now.", withRetryable(true))
		return
	}
	server.Cloud.redis.Del(ctx, redisKey)

	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Message: "Password reset successfully. Please sign in with your new password."})
}

type UserResponse struct {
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
}

func NewUserResponse(user db.User) UserResponse {
	return UserResponse{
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
	}
}

//
//// RegisterUser Register godoc
//// @Summary      Register a new user
//// @Description  Register a new user by providing the necessary details
//// @Tags         Accounts
//// @Accept       json
//// @Produce      json
//// @Param        user  body      CreateUserRequest   true  "User registration details"
//// @Success      201   {object}  documentModel.RegisterResponse "Successful registration response"
//// @Failure      400   {object}  documentModel.ErrorBadRequest      "Bad Request - validation error"
//// @Failure      400   {object}  documentModel.ErrorActiveType      "Bad Request - invalid active type"
//// @Failure      400   {object}  documentModel.ErrorUserGoal      "Bad Request - invalid goals"
//// @Failure      400   {object}  documentModel.ErrorEmailExist      "Conflict - user already exists"
//// @Failure      500   {object}  documentModel.ErrorServer        "Server error"
//// @Router       /api/register [post]
//func (server *Server) RegisterUser(ctx *gin.Context) {
//	var createUserReq CreateUserRequest
//	err := ctx.ShouldBindJSON(&createUserReq)
//	if err != nil {
//		ctx.JSON(http.StatusBadRequest, errorResponse(err))
//		return
//	}
//	_, err = server.store.GetUserByMail(ctx, createUserReq.Email)
//	if err == nil && !errors.Is(err, sql.ErrNoRows) {
//		ctx.JSON(http.StatusBadRequest, gin.H{"error": "user with this email already exists"})
//		return
//	}
//	//if !util.IsValidActiveType(createUserReq.ActiveType) {
//	//	ctx.JSON(http.StatusBadRequest, gin.H{"error": "invalid active type"})
//	//	return
//	//}
//	normalizeActiveType, err := util.NormalizeActiveType(createUserReq.ActiveType)
//	if err != nil {
//		ctx.JSON(http.StatusBadRequest, errorResponse(err))
//		return
//	}
//	normalizeGoals, err := util.NormalizeGoals(createUserReq.Goals)
//	if err != nil {
//		ctx.JSON(http.StatusBadRequest, errorResponse(err))
//		return
//	}
//	password, err := util.HashPassword(createUserReq.Password)
//	if err != nil {
//		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "error hashing password"})
//		return
//	}
//	user, err := server.store.CreateUser(ctx, db.CreateUserParams{
//		FirstName:    createUserReq.FirstName,
//		LastName:     createUserReq.LastName,
//		Email:        createUserReq.Email,
//		PasswordHash: password,
//		Gender:       createUserReq.Gender,
//		DateOfBirth:  createUserReq.DateOfBirth,
//		HeightCm:     createUserReq.HeightCm,
//		WeightKg:     createUserReq.WeightKg,
//		Role:         db.UserRoleUSER,
//		Goals:        normalizeGoals,
//		ActiveType:   normalizeActiveType,
//		Location:     sql.NullString{String: createUserReq.Location, Valid: true},
//	})
//	if err != nil {
//		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Cannot create user"})
//		return
//	}
//	ctx.JSON(http.StatusCreated, ResponseAPI{
//		Success: true,
//		Message: "User created",
//		Data: map[string]interface{}{
//			"user": NewUserResponse(user),
//		},
//	})
//}

type UserLoginRequest struct {
	Email    string `json:"email" binding:"required,email"`
	Password string `json:"password" binding:"required,min=8"`
}

// LoginUser Login godoc
// @Summary      Login using email and password
// @Description  Login using email and password
// @Tags         Accounts
// @Accept       json
// @Produce      json
// @Param        login  body      UserLoginRequest  true  "The login credentials"
// @Success      200    {object}  documentModel.LoginResponse     "Successful login response with Paseto"
// @Failure      401    {object}  documentModel.ErrorAuth         "Unauthorized - wrong email or password"
// @Failure      400    {object}  documentModel.ErrorAuth         "Bad Request - validation error"
// @Failure      500    {object}  documentModel.ErrorToken         "Server error"
// @Router       /api/login [post]
func (server *Server) LoginUser(ctx *gin.Context) {
	var loginUserReq UserLoginRequest
	err := ctx.ShouldBindJSON(&loginUserReq)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	user, err := server.store.GetUserByMail(ctx, loginUserReq.Email)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusUnauthorized, "AUTH_EMAIL_NOT_FOUND", "Email does not exist.", withField("email"))
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}
	err = util.CheckPassword(loginUserReq.Password, user.PasswordHash)
	if err != nil {
		writeCatalogError(ctx, http.StatusUnauthorized, "AUTH_PASSWORD_INCORRECT", "Incorrect password.", withField("password"))
		return
	}

	token, err := server.tokenMaker.CreateToken(token2.NewUserPayload(user), server.util.config.AccessTokenDuration)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}
	refreshToken, _, err := server.tokenMaker.CreateRefreshToken(server.util.config.RefreshTokenDuration, user.ID)
	// _ la refreshPayload
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}
	//ctx.SetCookie("refresh_token",
	//	refreshToken,
	//	int(server.util.config.RefreshTokenDuration.Seconds()),
	//	"/",
	//	"",
	//	true, true)
	if err := server.storeCurrentRefreshToken(ctx, user.ID, refreshToken); err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}
	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Logged in successfully",
		Data: map[string]interface{}{
			"token":         token,
			"refresh_token": refreshToken,
		},
	})
}

type GetUserInfoResponse struct {
	ID                int32         `json:"id"`
	FirstName         string        `json:"first_name"`
	LastName          string        `json:"last_name"`
	Email             string        `json:"email"`
	Gender            string        `json:"gender"`
	DateOfBirth       time.Time     `json:"date_of_birth"`
	HeightCm          float64       `json:"height_cm"`
	WeightKg          float64       `json:"weight_kg"`
	Role              db.UserRole   `json:"role"`
	Goals             []db.UserGoal `json:"goals"`
	ActiveType        db.ActiveType `json:"active_type"`
	CreatedAt         sql.NullTime  `json:"created_at"`
	UpdatedAt         sql.NullTime  `json:"updated_at"`
	Latitude          *float64      `json:"latitude"`
	Longitude         *float64      `json:"longitude"`
	ProfilePictureURL string        `json:"profile_picture_url"`
}

// ViewUserInformation godoc
// @Summary      Get user information
// @Description  Retrieves information about the currently authorized user
// @Tags         Accounts
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Success      200  {object}  documentModel.UserPayload        "User information retrieved successfully"
// @Failure      401  {object}  documentModel.ErrorUnauthorized  "Unauthorized - User not logged in"
// @Router       /api/user_info [get]
func (server *Server) ViewUserInformation(ctx *gin.Context) {
	payload, exist := ctx.Get(authorizationPayloadKey)
	if !exist {
		writeCatalogError(ctx, http.StatusUnauthorized, "AUTH_ACCESS_TOKEN_MISSING", "You need to sign in to continue.")
		return
	}
	userPayload, ok := payload.(*token2.Payload)
	if !ok {
		writeCatalogError(ctx, http.StatusUnauthorized, "AUTH_ACCESS_TOKEN_INVALID", "Your session is invalid. Please sign in again.")
		return
	}
	user, err := server.store.GetUserById(ctx, userPayload.User.ID)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}
	location, err := server.store.GetUserLocation(ctx, userPayload.User.ID)
	var latitude *float64
	var longitude *float64

	if err != nil {
		if err == sql.ErrNoRows {
			latitude = nil
			longitude = nil
		} else {
			writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
			return
		}
	} else {
		lat := interfaceFloat64(location.Latitude)
		lng := interfaceFloat64(location.Longitude)
		latitude = &lat
		longitude = &lng
	}
	ctx.JSON(http.StatusOK, GetUserInfoResponse{
		ID:                user.ID,
		FirstName:         user.FirstName,
		LastName:          user.LastName,
		Email:             user.Email,
		Gender:            user.Gender,
		DateOfBirth:       user.DateOfBirth,
		HeightCm:          user.HeightCm,
		WeightKg:          user.WeightKg,
		Role:              user.Role,
		Goals:             user.Goals,
		ActiveType:        user.ActiveType,
		CreatedAt:         user.CreatedAt,
		UpdatedAt:         user.UpdatedAt,
		Latitude:          latitude,
		Longitude:         longitude,
		ProfilePictureURL: user.ProfilePictureUrl.String,
	})
}

type UpdateUserRequest struct {
	FirstName         string        `json:"first_name"`
	LastName          string        `json:"last_name"`
	Gender            string        `json:"gender"`
	DateOfBirth       time.Time     `json:"date_of_birth"`
	HeightCm          float64       `json:"height_cm"`
	WeightKg          float64       `json:"weight_kg"`
	Goals             []db.UserGoal `json:"goals"`
	Latitude          *float64      `json:"latitude"`
	Longitude         *float64      `json:"longitude"`
	ProfilePictureURL string        `json:"profile_picture_url"`
}

// UpdateUser godoc
// @Summary      Update user information
// @Description  Allows authorized users or admins to update user information
// @Tags         Accounts
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        id      path      int              true  "ID of the user to update"
// @Param        user    body      UpdateUserRequest  true  "Updated user information"
// @Success      200     {object}  ResponseAPI        "User updated successfully"
// @Failure      401     {object}  documentModel.ErrorUnauthorized  "Unauthorized - User not authorized to update"
// @Failure      400     {object}  documentModel.ErrorGoal  "Bad Request - Invalid update payload"
// @Failure      500     {object}  documentModel.ErrorServer "Internal Server Error - Database or other failure"
// @Router       /api/users/{id} [post]
func (server *Server) UpdateUser(ctx *gin.Context) {
	var updateUserRequest UpdateUserRequest
	_, id := server.VerifyPermission(ctx, db.UserRoleADMIN)
	if id == 0 {
		return
	}
	err := ctx.ShouldBindJSON(&updateUserRequest)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	goals, err := util.NormalizeGoals(updateUserRequest.Goals)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, "Error normalizing goals")
		return
	}
	var location sql.NullString
	if updateUserRequest.Latitude != nil && updateUserRequest.Longitude != nil {
		location = sql.NullString{
			String: fmt.Sprintf("SRID=4326;POINT(%f %f)", *updateUserRequest.Longitude, *updateUserRequest.Latitude),
			Valid:  true,
		}
	}
	var pfpUrl sql.NullString
	if updateUserRequest.ProfilePictureURL != "" {
		pfpUrl = sql.NullString{String: updateUserRequest.ProfilePictureURL, Valid: true}
	} else {
		pfpUrl = sql.NullString{Valid: false}
	}
	user, err := server.store.UpdateUser(ctx, db.UpdateUserParams{
		FirstName:   updateUserRequest.FirstName,
		LastName:    updateUserRequest.LastName,
		Gender:      updateUserRequest.Gender,
		DateOfBirth: updateUserRequest.DateOfBirth,
		HeightCm:    updateUserRequest.HeightCm,
		WeightKg:    updateUserRequest.WeightKg,
		Goals:       goals,
		Location:    location,
		Column9:     pfpUrl,
		ID:          int32(id),
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "PROFILE_UPDATE_FAILED", "Unable to update your profile right now.", withRetryable(true))
		return
	}
	if _, err := server.recordUserBodyMetricIfChanged(ctx, user.ID, user.HeightCm, user.WeightKg, "profile_update"); err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "PROFILE_UPDATE_FAILED", "Unable to update your profile right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Message: "Update user successfully!", Data: map[string]interface{}{
		"user": user,
	}})
}

type updateBodyMetricsRequest struct {
	HeightCm float64 `json:"height_cm" binding:"required,min=80,max=250"`
	WeightKg float64 `json:"weight_kg" binding:"required,min=25,max=300"`
}

type listBodyMetricsRequest struct {
	StartDate string `form:"start_date" binding:"required,datetime=2006-01-02"`
	EndDate   string `form:"end_date" binding:"required,datetime=2006-01-02"`
}

type BodyMetricPointResponse struct {
	ID         int32     `json:"id"`
	HeightCm   float64   `json:"height_cm"`
	WeightKg   float64   `json:"weight_kg"`
	Source     string    `json:"source"`
	RecordedAt time.Time `json:"recorded_at"`
}

type BodyMetricsSummaryResponse struct {
	StartWeightKg float64 `json:"start_weight_kg"`
	EndWeightKg   float64 `json:"end_weight_kg"`
	DeltaKg       float64 `json:"delta_kg"`
	Trend         string  `json:"trend"`
	Suggestion    string  `json:"suggestion"`
}

type BodyMetricsResponse struct {
	Points  []BodyMetricPointResponse  `json:"points"`
	Summary BodyMetricsSummaryResponse `json:"summary"`
}

func (server *Server) UpdateMyBodyMetrics(ctx *gin.Context) {
	var req updateBodyMetricsRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}
	user, err := server.store.GetUserById(ctx, payload.User.ID)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "PROFILE_UPDATE_FAILED", "Unable to update your profile right now.", withRetryable(true))
		return
	}
	updated, err := server.store.UpdateUser(ctx, db.UpdateUserParams{
		FirstName:   user.FirstName,
		LastName:    user.LastName,
		Gender:      user.Gender,
		DateOfBirth: user.DateOfBirth,
		HeightCm:    req.HeightCm,
		WeightKg:    req.WeightKg,
		Goals:       user.Goals,
		Location:    sql.NullString{},
		Column9:     user.ProfilePictureUrl,
		ID:          user.ID,
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "PROFILE_UPDATE_FAILED", "Unable to update your profile right now.", withRetryable(true))
		return
	}
	metric, err := server.recordUserBodyMetricIfChanged(ctx, updated.ID, updated.HeightCm, updated.WeightKg, "manual")
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "PROFILE_UPDATE_FAILED", "Unable to update your profile right now.", withRetryable(true))
		return
	}
	ctx.JSON(http.StatusOK, gin.H{
		"user":   updated,
		"metric": bodyMetricPointResponse(metric),
	})
}

func (server *Server) ListMyBodyMetrics(ctx *gin.Context) {
	var req listBodyMetricsRequest
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}
	startDate, err := time.Parse("2006-01-02", req.StartDate)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "Invalid start_date format"})
		return
	}
	endDate, err := time.Parse("2006-01-02", req.EndDate)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "Invalid end_date format"})
		return
	}
	if !endDate.After(startDate) {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "end_date must be after start_date"})
		return
	}
	user, err := server.store.GetUserById(ctx, payload.User.ID)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "BODY_METRICS_LOAD_FAILED", "Unable to load body metrics right now.", withRetryable(true))
		return
	}
	if _, err := server.recordUserBodyMetricIfChanged(ctx, user.ID, user.HeightCm, user.WeightKg, "profile_snapshot"); err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "BODY_METRICS_LOAD_FAILED", "Unable to load body metrics right now.", withRetryable(true))
		return
	}
	metrics, err := server.store.ListUserBodyMetricsBetween(ctx, db.ListUserBodyMetricsBetweenParams{
		UserID:    payload.User.ID,
		StartTime: startDate,
		EndTime:   endDate.AddDate(0, 0, 1),
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "BODY_METRICS_LOAD_FAILED", "Unable to load body metrics right now.", withRetryable(true))
		return
	}
	points := make([]BodyMetricPointResponse, 0, len(metrics))
	for _, metric := range metrics {
		points = append(points, bodyMetricPointResponse(metric))
	}
	ctx.JSON(http.StatusOK, BodyMetricsResponse{
		Points:  points,
		Summary: buildBodyMetricsSummary(points, user.Goals),
	})
}

func (server *Server) recordUserBodyMetricIfChanged(ctx *gin.Context, userID int32, heightCm float64, weightKg float64, source string) (db.UserBodyMetric, error) {
	latest, err := server.store.GetLatestUserBodyMetric(ctx, userID)
	if err == nil && math.Abs(latest.HeightCm-heightCm) < 0.1 && math.Abs(latest.WeightKg-weightKg) < 0.1 {
		return latest, nil
	}
	if err != nil && !errors.Is(err, sql.ErrNoRows) {
		return db.UserBodyMetric{}, err
	}
	return server.store.CreateUserBodyMetric(ctx, db.CreateUserBodyMetricParams{
		UserID:     userID,
		HeightCm:   heightCm,
		WeightKg:   weightKg,
		Source:     source,
		RecordedAt: sql.NullTime{Time: time.Now(), Valid: true},
	})
}

func bodyMetricPointResponse(metric db.UserBodyMetric) BodyMetricPointResponse {
	return BodyMetricPointResponse{
		ID:         metric.ID,
		HeightCm:   metric.HeightCm,
		WeightKg:   metric.WeightKg,
		Source:     metric.Source,
		RecordedAt: metric.RecordedAt,
	}
}

func buildBodyMetricsSummary(points []BodyMetricPointResponse, goals []db.UserGoal) BodyMetricsSummaryResponse {
	if len(points) == 0 {
		return BodyMetricsSummaryResponse{
			Trend:      "stable",
			Suggestion: "Update your weight regularly to see whether your plan is moving in the right direction.",
		}
	}
	startWeight := points[0].WeightKg
	endWeight := points[len(points)-1].WeightKg
	delta := endWeight - startWeight
	trend := "stable"
	if delta > 0.1 {
		trend = "up"
	} else if delta < -0.1 {
		trend = "down"
	}
	return BodyMetricsSummaryResponse{
		StartWeightKg: startWeight,
		EndWeightKg:   endWeight,
		DeltaKg:       delta,
		Trend:         trend,
		Suggestion:    buildBodyMetricSuggestion(delta, goals),
	}
}

func buildBodyMetricSuggestion(delta float64, goals []db.UserGoal) string {
	weightLoss := false
	muscleGain := false
	for _, goal := range goals {
		switch goal {
		case db.UserGoalWEIGHTLOSS:
			weightLoss = true
		case db.UserGoalMUSCLEGAIN:
			muscleGain = true
		}
	}
	if weightLoss && delta > 0.1 {
		return "Your weight is trending up while your goal is weight loss. Review your meal plan, calorie target, and workout consistency."
	}
	if muscleGain && delta < -0.1 {
		return "Your weight is trending down while your goal is muscle gain. Consider increasing calories, protein, or adjusting your plan."
	}
	if math.Abs(delta) <= 0.1 {
		return "Your weight is stable. Keep logging consistently so the app can detect a clearer trend."
	}
	return "Your trend looks aligned enough for now. Keep checking progress and adjust your plan if it stalls."
}

// DeleteUser godoc
// @Summary      Delete a user
// @Description  Deletes the user with the given ID if authorized
// @Tags         Accounts
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        id   path      int     true  "ID of the user to delete"
// @Success      200  {object}  ResponseAPI        "User deleted successfully"
// @Failure      401  {object}  documentModel.ErrorUnauthorized  "Unauthorized - User not authorized to delete"
// @Failure      500  {object}  documentModel.ErrorServer "Internal Server Error - Database or other failure"
// @Router       /api/users/{id} [delete]
func (server *Server) DeleteUser(ctx *gin.Context) {
	_, id := server.VerifyPermission(ctx, db.UserRoleADMIN)
	if id == 0 {
		return
	}
	err := server.store.DeleteUser(ctx, int32(id))
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "ACCOUNT_DELETE_FAILED", "Unable to delete the account right now.", withRetryable(true))
		return
	}
	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Message: "Delete user successfully!"})
}

type RefreshTokenRequest struct {
	RefreshToken string `json:"refresh_token" binding:"required"`
}

type RefreshTokenResponse struct {
	AccessToken  string `json:"access_token"`
	ExpiresIn    int64  `json:"expires_in"`
	RefreshToken string `json:"refresh_token,omitempty"`
}

func (server *Server) RefreshToken(ctx *gin.Context) {
	var req RefreshTokenRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.tokenMaker.VerifyRefreshToken(req.RefreshToken)
	if err != nil {
		writeCatalogError(ctx, http.StatusUnauthorized, "AUTH_REFRESH_TOKEN_INVALID", "Refresh token is invalid or expired.")
		return
	}
	storedToken, err := server.getStoredRefreshToken(ctx, payload.UserID)
	if err == redis.Nil {
		writeCatalogError(ctx, http.StatusUnauthorized, "AUTH_REFRESH_TOKEN_REVOKED", "This session is no longer valid. Please sign in again.")
		return
	}
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	if storedToken != req.RefreshToken {
		writeCatalogError(ctx, http.StatusUnauthorized, "AUTH_REFRESH_TOKEN_ROTATED", "This session has been replaced by a newer login.")
		return
	}
	user, err := server.store.GetUserById(ctx, payload.UserID)
	if err == sql.ErrNoRows {
		writeCatalogError(ctx, http.StatusUnauthorized, "AUTH_USER_NOT_FOUND", "Account was not found.")
		return
	}
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	newAccessToken, err := server.tokenMaker.CreateToken(token2.NewUserPayload(user), server.util.config.AccessTokenDuration)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	newRefreshToken, _, err := server.tokenMaker.CreateRefreshToken(server.util.config.RefreshTokenDuration, user.ID)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}
	if err := server.storeCurrentRefreshToken(ctx, user.ID, newRefreshToken); err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	expiresIn := time.Now().Add(server.util.config.AccessTokenDuration)

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Token refreshed successfully",
		Data: map[string]interface{}{
			"access_token":  newAccessToken,
			"refresh_token": newRefreshToken,
			"expires_time":  expiresIn,
		},
	})
}

type LogoutRequest struct {
	RefreshToken string `json:"refresh_token" binding:"required"`
}

func (server *Server) Logout(ctx *gin.Context) {
	var req LogoutRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}
	if err := server.deleteCurrentRefreshToken(ctx, payload.User.ID); err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "AUTH_LOGOUT_FAILED", "Unable to sign out right now. Please try again.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Logged out successfully",
	})
}

func (server *Server) VerifyPermission(ctx *gin.Context, VerifyRoles ...db.UserRole) (*token2.Payload, int) {
	userId := ctx.Param("id")
	userPayload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return &token2.Payload{}, 0
	}
	id, err := strconv.ParseInt(userId, 10, 32)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return &token2.Payload{}, 0
	}
	var check = false
	for _, role := range VerifyRoles {
		if userPayload.User.Role == role {
			check = true
			break
		}
	}
	if userPayload.User.ID != int32(id) && !check {
		writeCatalogError(ctx, http.StatusForbidden, "FORBIDDEN", "You do not have permission to perform this action.")
		return &token2.Payload{}, 0
	}
	return userPayload, int(id)
}

func (server *Server) GetPayload(ctx *gin.Context) (*token2.Payload, error) {
	payload, exist := ctx.Get(authorizationPayloadKey)
	if !exist {
		return &token2.Payload{}, errAuthRequired
	}
	userPayload, ok := payload.(*token2.Payload)
	if !ok {
		return &token2.Payload{}, errAuthorizationPayloadInvalid
	}
	return userPayload, nil
}
