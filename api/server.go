package api

import (
	"fmt"
	"github.com/gin-contrib/cors"
	"github.com/gin-gonic/gin"
	"github.com/gin-gonic/gin/binding"
	"github.com/go-playground/validator/v10"
	"github.com/go-redis/redis_rate/v10"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	_ "github.com/pepes0cool/simplicity/docs"
	"github.com/pepes0cool/simplicity/token"
	"github.com/pepes0cool/simplicity/util"
	validator2 "github.com/pepes0cool/simplicity/validator"
	"github.com/redis/go-redis/v9"
	"github.com/swaggo/files"
	"github.com/swaggo/gin-swagger"
	"log"
	"time"
)

type Util struct {
	config   util.Config
	mailer   util.EmailSender
	mailChan chan util.EmailPayload
}
type Redis struct {
	redis   *redis.Client
	limiter *redis_rate.Limiter
}
type Server struct {
	store      *db.SQLStore
	tokenMaker token.Maker
	router     *gin.Engine
	meili      *MeiliClient
	redisOp    *Redis
	util       *Util
}

func NewServer(config util.Config, store *db.SQLStore) (*Server, error) {
	tokenMaker, err := token.NewPasetoMaker(config.TokenSymmetricKey)
	if err != nil {
		return nil, fmt.Errorf("can not create a token maker: %w", err)
	}
	meili := NewMeiliClient(config.MeiliHost, config.MeiliAPIKey)
	opt, err := redis.ParseURL(config.RedisUrl)
	if err != nil {
		return nil, fmt.Errorf("can not parse redis url: %w", err)
	}
	redisClient := redis.NewClient(opt)
	limiter := redis_rate.NewLimiter(redisClient)
	mailer := util.NewResendEmailSender(config.ResendAPIKey, config.ResendFromEmail, config.ResendName)
	server := &Server{
		store:      store,
		tokenMaker: tokenMaker,
		meili:      meili,
		redisOp: &Redis{
			redis:   redisClient,
			limiter: limiter,
		},
		util: &Util{
			config:   config,
			mailer:   mailer,
			mailChan: make(chan util.EmailPayload, 100),
		},
	}
	for i := 0; i < 3; i++ {
		go server.emailWorker()
	}
	server.SetUpRouter()
	return server, nil
}

func (server *Server) SetUpRouter() {
	router := gin.Default()
	//err := router.SetTrustedProxies([]string{"127.0.0.1"})
	//if err != nil {
	//	return
	//}
	router.Use(cors.New(cors.Config{
		AllowOrigins:     []string{"http://localhost:3000", "http://127.0.0.1:3000"},
		AllowMethods:     []string{"GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"},
		AllowHeaders:     []string{"Origin", "Content-Type", "Authorization", "Accept"},
		ExposeHeaders:    []string{"Content-Length"},
		AllowCredentials: true,
	}))
	authLimiter := RateLimitMiddleware(server, 60, time.Minute)
	authGroup := router.Group("/", AuthMiddleware(server), authLimiter)
	adminGroup := authGroup.Group("/", AuthMiddleware(server), RoleMiddleware(db.UserRoleADMIN))
	publicLimiter := RateLimitMiddleware(server, 5, time.Minute*5)
	//trainerGroup := authGroup.Group("/", AuthMiddleware(server), RoleMiddleware(db.UserRoleTRAINER))
	validate, ok := binding.Validator.Engine().(*validator.Validate)
	if ok {
		err := validate.RegisterValidation("email_validation", validator2.ValidateEmail)
		if err != nil {
			return
		}
	}
	router.Static("static/exercise", "./static/exercises")
	//router.POST("/api/register", publicLimiter, server.RegisterUser)
	otpRequestLimiter := RateLimitMiddleware(server, 10, time.Minute)
	otpVerifyLimiter := RateLimitMiddleware(server, 30, time.Minute)
	router.POST("/api/signup/otp", otpRequestLimiter, server.RequestOTP)
	router.POST("/api/signup/verify", otpVerifyLimiter, server.VerifyOTP)
	router.GET("/auth/google/login", server.GoogleLogin)
	router.GET("/auth/google/callback", server.GoogleCallback)
	router.POST("/auth/google/signup", server.CreateUserGoogle)
	router.POST("/api/checkemail", authLimiter, server.CheckEmailAvailability)
	router.POST("/api/login", publicLimiter, server.LoginUser)
	router.POST("/api/refresh", publicLimiter, server.RefreshToken)
	router.GET("/swagger/*any", ginSwagger.WrapHandler(swaggerFiles.Handler))

	authGroup.GET("/api/user_info", server.ViewUserInformation)
	authGroup.POST("/api/user/update/:id", server.UpdateUser)
	authGroup.DELETE("/api/user/:id", server.DeleteUser)
	authGroup.GET("/api/forums", server.ListForums)
	adminGroup.POST("/api/forum/create", server.CreateForum)
	adminGroup.PUT("/api/forum/update", server.UpdateForum)
	adminGroup.DELETE("/api/forum/:id", server.DeleteForum)
	authGroup.POST("/api/forum/:forum_id/posts", server.CreatePost)
	authGroup.POST("/api/post/:post_id/comments", server.CreateComment)
	authGroup.GET("/api/forum/:forum_id/posts", server.GetPostByForum)
	authGroup.GET("/api/post/:post_id/comments", server.GetCommentByPost)
	authGroup.GET("/api/exercises", server.ListExercise)
	authGroup.GET("/api/exercises/search", server.SearchExercises)
	authGroup.GET("/api/exercises/:id", server.GetExerciseInfo)
	authGroup.GET("/api/exercises/:id/detail", server.GetExerciseDetail)
	authGroup.GET("/api/exercises/:id/images", server.GetExerciseGif)
	authGroup.POST("/api/workout/create", server.createWorkout)
	authGroup.GET("/api/nearby", server.FindNearbyUsers)
	authGroup.POST("/api/logout", server.Logout)
	server.router = router
}

func errorResponse(err error) gin.H {
	return gin.H{"error": err.Error()}
}

func (server *Server) Start(address string) error {
	return server.router.Run(address)
}

func (s *Server) emailWorker() {
	for payload := range s.util.mailChan {
		err := s.util.mailer.SendEmail(payload.Subject, payload.Content, payload.To, nil, nil, nil)
		if err != nil {
			log.Printf("Worker failed to send to %s: %v", payload.To, err)
		}
	}
}

//func (server *Server) UpgradeToWS(c *gin.Context) (*websocket.Conn, error) {
//	conn, err := upgrader.Upgrade(c.Writer, c.Request, nil)
//	if err != nil {
//		fmt.Printf("Failed to upgrade to WebSocket: %v\n", err)
//		return nil, err
//	}
//	return conn, nil
//}
