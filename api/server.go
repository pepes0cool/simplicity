package api

import (
	"fmt"
	"log"
	"net/http"
	"time"

	"github.com/gin-contrib/cors"
	"github.com/gin-gonic/gin"
	"github.com/gin-gonic/gin/binding"
	"github.com/go-playground/validator/v10"
	"github.com/go-redis/redis_rate/v10"
	"github.com/pepes0cool/simplicity/cloud_ops"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/payment"
	"github.com/pepes0cool/simplicity/payment/payos"
	"github.com/pepes0cool/simplicity/payment/vnpay"
	"github.com/pepes0cool/simplicity/token"
	"github.com/pepes0cool/simplicity/util"
	validator2 "github.com/pepes0cool/simplicity/validator"
	"github.com/redis/go-redis/v9"
	swaggerFiles "github.com/swaggo/files"
	ginSwagger "github.com/swaggo/gin-swagger"
)

type Util struct {
	config   util.Config
	mailer   util.EmailSender
	mailChan chan util.EmailPayload
}
type CloudOps struct {
	redis     *redis.Client
	limiter   *redis_rate.Limiter
	S3Storage cloud_ops.CloudStorage
}
type Server struct {
	store          db.Store
	tokenMaker     token.Maker
	router         *gin.Engine
	meili          *MeiliClient
	inference      *InferenceClient
	planner        AIPlanner
	workoutClient  *WorkoutTrackingClient
	foodLookup     *FoodLookupService
	Cloud          *CloudOps
	util           *Util
	paymentService *PaymentService
	pushSender     pushSender
	fcmBridge      *fcmBridge
	pushTimeout    time.Duration
}

func NewServer(config util.Config, store db.Store) (*Server, error) {
	tokenMaker, err := token.NewPasetoMaker(config.TokenSymmetricKey)
	if err != nil {
		return nil, fmt.Errorf("can not create a token maker: %w", err)
	}
	meili := NewMeiliClient(config.MeiliHost, config.MeiliAPIKey)
	inference := NewInferenceClient(config.InferenceServiceURL)
	workoutClient := NewWorkoutTrackingClient(config.WorkoutServiceURL, config.WorkoutPublicURL)
	foodLookup := NewFoodLookupService(store)
	opt, err := redis.ParseURL(config.RedisUrl)
	if err != nil {
		return nil, fmt.Errorf("can not parse redis url: %w", err)
	}
	redisClient := redis.NewClient(opt)
	limiter := redis_rate.NewLimiter(redisClient)
	mailer, err := util.NewEmailSender(config)
	if err != nil {
		return nil, fmt.Errorf("can not create email sender: %w", err)
	}
	CloudStorage, err := cloud_ops.NewR2Store(config.R2API, config.R2AccessKeyID, config.R2SecretAccessKey,
		config.R2AppBucket, config.R2PublicDomain)
	if err != nil {
		return nil, fmt.Errorf("can not create cloud storage: %w", err)
	}
	server := &Server{
		store:         store,
		tokenMaker:    tokenMaker,
		meili:         meili,
		inference:     inference,
		workoutClient: workoutClient,
		foodLookup:    foodLookup,
		pushSender:    newPushSender(config),
		fcmBridge:     newFCMBridge(config),
		pushTimeout:   config.PushWebhookTimeout,
		Cloud: &CloudOps{
			redis:     redisClient,
			limiter:   limiter,
			S3Storage: CloudStorage,
		},
		util: &Util{
			config:   config,
			mailer:   mailer,
			mailChan: make(chan util.EmailPayload, 100),
		},
	}

	vnpayGW := vnpay.NewVNPayGateway(config)
	payosGW := payos.NewPayOSGateway(config)

	server.paymentService = &PaymentService{
		Gateways: map[string]payment.Gateway{
			"VNPAY": vnpayGW,
			"PAYOS": payosGW,
		},
		VNPay: vnpayGW,
		PayOS: payosGW,
	}

	for i := 0; i < 3; i++ {
		go server.emailWorker()
	}
	if err := server.runStartupSeedIfEnabled(config); err != nil {
		return nil, err
	}
	server.startCronJobs()
	server.SetUpRouter()
	return server, nil
}

func (server *Server) SetUpRouter() {
	router := gin.Default()
	// In Docker, we trust all proxies to allow Nginx to pass the real client IP
	err := router.SetTrustedProxies([]string{
		"127.0.0.1",
		"10.0.0.0/8",
		"172.16.0.0/12",
		"192.168.0.0/16",
	})
	if err != nil {
		log.Printf("Failed to set trusted proxies: %v", err)
	}

	router.Use(cors.New(cors.Config{
		AllowOrigins:     []string{"http://localhost:3000", "http://127.0.0.1:3000", "http://localhost:8081", "http://127.0.0.1:8081", "https://simplicityfitness.site"},
		AllowMethods:     []string{"GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"},
		AllowHeaders:     []string{"Origin", "Content-Type", "Authorization", "Accept"},
		ExposeHeaders:    []string{"Content-Length"},
		AllowCredentials: true,
	}))
	router.Use(func(ctx *gin.Context) {
		if ctx.Request.Method == "GET" && ctx.Request.URL != nil && len(ctx.Request.URL.Path) >= len("/static/exercise/") &&
			ctx.Request.URL.Path[:len("/static/exercise/")] == "/static/exercise/" {
			ctx.Header("Cache-Control", "public, max-age=604800, stale-while-revalidate=86400")
		}
		ctx.Next()
	})
	authLimiter := RateLimitMiddleware(server, "auth", 100, time.Minute)
	authGroup := router.Group("/", AuthMiddleware(server), authLimiter)
	adminGroup := authGroup.Group("/", AuthMiddleware(server), RoleMiddleware(db.UserRoleADMIN))
	publicLimiter := RateLimitMiddleware(server, "public", 30, time.Minute)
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
	otpRequestLimiter := RateLimitMiddleware(server, "otp_req", 5, time.Minute)
	otpVerifyLimiter := RateLimitMiddleware(server, "otp_verify", 10, time.Minute)
	router.POST("/api/signup/otp", otpRequestLimiter, server.RequestOTP)
	router.POST("/api/signup/verify", otpVerifyLimiter, server.VerifyOTP)
	router.POST("/api/password/forgot", otpRequestLimiter, server.RequestPasswordResetOTP)
	router.POST("/api/password/reset", otpVerifyLimiter, server.ResetPassword)
	router.GET("/auth/google/login", server.GoogleLogin)
	router.GET("/auth/google/callback", server.GoogleCallback)
	router.POST("/auth/google/signup/otp", otpRequestLimiter, server.RequestGoogleSignupOTP)
	router.POST("/auth/google/signup/verify", otpVerifyLimiter, server.VerifyGoogleSignupOTP)
	router.POST("/auth/google/signup", server.CreateUserGoogle)
	router.GET("/api/foods/image_proxy", server.ProxyFoodImage)
	router.GET("/api/exercises/image_proxy", server.ProxyExerciseImage)
	router.POST("/api/checkemail", authLimiter, server.CheckEmailAvailability)
	router.POST("/api/login", publicLimiter, server.LoginUser)
	router.POST("/api/refresh", publicLimiter, server.RefreshToken)
	router.POST("/internal/push/fcm", server.DeliverFCMWebhook)
	router.HEAD("/api/health", func(ctx *gin.Context) {
		ctx.Status(http.StatusOK)
	})
	router.GET("/swagger/*any", ginSwagger.WrapHandler(swaggerFiles.Handler))

	authGroup.GET("/api/user_info", server.ViewUserInformation)
	authGroup.GET("/api/personalization/why/latest", server.getLatestPersonalizationLog)
	authGroup.GET("/api/personalization/why/plan/:plan_id", server.getPersonalizationLogByPlanID)
	authGroup.GET("/api/personalization/suggestions", server.listPersonalizationSuggestions)
	authGroup.POST("/api/personalization/suggestions/:id/outcome", server.submitSuggestionOutcome)
	authGroup.GET("/api/users/:id/profile", server.GetPublicUserProfile)
	authGroup.GET("/api/users/me/settings", server.GetUserSettings)
	authGroup.PUT("/api/users/me/settings", server.UpdateUserSettings)
	authGroup.GET("/api/users/me/body-metrics", server.ListMyBodyMetrics)
	authGroup.PUT("/api/users/me/body-metrics", server.UpdateMyBodyMetrics)
	authGroup.POST("/api/user/update/:id", server.UpdateUser)
	authGroup.DELETE("/api/user/:id", server.DeleteUser)
	authGroup.GET("/api/forums", server.ListForums)
	authGroup.GET("/api/challenges", server.ListChallenges)
	authGroup.GET("/api/challenges/:id", server.GetChallengeDetail)
	authGroup.POST("/api/challenges/:id/join", server.JoinChallenge)
	authGroup.POST("/api/challenges/:id/checkin", server.CheckinChallenge)
	authGroup.GET("/api/challenges/:id/progress", server.GetChallengeProgress)
	authGroup.GET("/api/challenges/:id/leaderboard", server.GetChallengeLeaderboard)
	adminGroup.POST("/api/forum/create", server.CreateForum)
	adminGroup.PUT("/api/forum/update", server.UpdateForum)
	adminGroup.DELETE("/api/forum/:id", server.DeleteForum)
	adminGroup.GET("/api/admin/users", server.AdminListUsers)
	adminGroup.GET("/api/admin/users/active", server.AdminListActiveUsers)
	adminGroup.POST("/api/admin/users", server.AdminCreateUser)
	adminGroup.POST("/api/admin/food", server.AdminCreateFood)
	adminGroup.DELETE("/api/admin/food/:id", server.AdminDeleteFood)
	adminGroup.POST("/api/admin/exercises", server.AdminCreateExercise)
	adminGroup.DELETE("/api/admin/exercises/:id", server.AdminDeleteExercise)
	adminGroup.POST("/api/admin/personalization/evaluate", server.adminEvaluatePersonalization)

	// Subscription Plans
	adminGroup.POST("/api/admin/features", server.createFeature)
	adminGroup.GET("/api/admin/features", server.listFeatures)
	adminGroup.DELETE("/api/admin/features/:machine_name", server.DeleteFeature)
	adminGroup.POST("/api/admin/plans", server.createPlan)
	adminGroup.GET("/api/admin/plans", server.listPlans)
	adminGroup.POST("/api/admin/vouchers", server.createVoucher)
	adminGroup.GET("/api/admin/vouchers", server.listVouchers)
	adminGroup.GET("/api/admin/vouchers/redemptions", server.AdminListVoucherRedemptions)
	adminGroup.POST("/api/admin/vouchers/:id/disable", server.disableVoucher)
	adminGroup.POST("/api/admin/vouchers/:id/enable", server.enableVoucher)
	authGroup.GET("/api/subscriptions/plans", server.listUserSubscriptions)
	authGroup.GET("/api/subscriptions/status", server.getSubscriptionStatus)
	authGroup.GET("/api/me/entitlements", server.getMyEntitlements)
	authGroup.POST("/api/vouchers/redeem", server.redeemVoucher)
	adminGroup.POST("/api/admin/plans/:id", server.updatePlan)
	adminGroup.DELETE("/api/admin/plans/:id", server.deletePlan)
	adminGroup.GET("/api/admin/plans/:id/subscribers", server.listPlanSubscribers)

	authGroup.POST("/api/subscriptions/checkout", server.createCheckoutSession)
	authGroup.POST("/api/subscriptions/:id/cancel", server.cancelSubscription)
	authGroup.POST("/api/subscriptions/:id/renew", server.renewSubscription)
	router.GET("/api/subscriptions/vnpay/ipn", server.handleVNPayIPN)
	router.POST("/api/subscriptions/payos/webhook", server.handlePayOSWebhook)

	adminGroup.GET("/api/admin/report/pdf", server.AdminExportReportPDF)
	adminGroup.GET("/api/admin/statistics", server.AdminGetStatistics)
	adminGroup.POST("/api/admin/bosses/setup", server.AdminInitBossUpload)
	adminGroup.POST("/api/admin/bosses", server.AdminFinalizeBoss)
	adminGroup.GET("/api/admin/bosses", server.AdminListBosses)
	adminGroup.DELETE("/api/admin/bosses/:id", server.AdminDeleteBoss)
	adminGroup.POST("/api/admin/soundtracks/setup", server.AdminInitSoundtrackUpload)
	adminGroup.POST("/api/admin/soundtracks", server.AdminFinalizeSoundtrack)
	adminGroup.GET("/api/admin/soundtracks", server.AdminListSoundtracks)
	adminGroup.DELETE("/api/admin/soundtracks/:id", server.AdminDeleteSoundtrack)
	authGroup.POST("/api/forum/:forum_id/posts", server.CreatePost)
	authGroup.POST("/api/post/:post_id/comments", server.CreateComment)
	authGroup.GET("/api/forum/:forum_id/posts", server.GetPostByForum)
	authGroup.GET("/api/post/:post_id/comments", server.GetCommentByPost)
	authGroup.PUT("/api/post/:post_id/reaction", server.ReactPost)
	authGroup.DELETE("/api/post/:post_id/reaction", server.UnreactPost)
	authGroup.PUT("/api/comment/:comment_id/reaction", server.ReactComment)
	authGroup.DELETE("/api/comment/:comment_id/reaction", server.UnreactComment)
	authGroup.GET("/api/exercises", server.ListExercise)
	authGroup.GET("/api/exercises/search", server.SearchExercises)
	authGroup.GET("/api/foods/search", server.SearchFoods)
	authGroup.GET("/api/exercises/:id", server.GetExerciseInfo)
	authGroup.GET("/api/exercises/:id/detail", server.GetExerciseDetail)
	authGroup.GET("/api/exercises/:id/images", server.GetExerciseGif)
	authGroup.POST("/api/recommendations/starter-plan", server.GenerateStarterPlan)
	authGroup.POST("/api/workout/create", server.createWorkout)
	authGroup.GET("/api/workout", server.listWorkouts)
	authGroup.GET("/api/workout/:id", server.getWorkoutDetail)
	authGroup.PUT("/api/workout/:id/image", server.UpdateWorkoutImage)
	authGroup.DELETE("/api/workout/:id", server.DeleteWorkout)
	authGroup.DELETE("/api/workout/:id/exercises/:exercise_id", server.DeleteWorkoutExercise)
	authGroup.GET("/api/nearby", server.FindNearbyUsers)
	authGroup.POST("/api/notifications/devices", server.RegisterPushToken)
	authGroup.DELETE("/api/notifications/devices", server.DeletePushToken)
	authGroup.GET("/api/notifications", server.ListNotifications)
	authGroup.GET("/api/notifications/unread_count", server.GetUnreadNotificationCount)
	authGroup.POST("/api/notifications/:id/read", server.MarkNotificationRead)
	authGroup.POST("/api/notifications/read", server.MarkNotificationsRead)
	authGroup.POST("/api/notifications/read_all", server.MarkAllNotificationsRead)
	authGroup.POST("/api/logout", server.Logout)
	authGroup.GET("/api/get_upload_url", server.GeneratePresignedURLForUpload)
	authGroup.POST("/api/session/start", server.StartWorkoutSession)
	authGroup.GET("/api/session/me", server.GetActiveSession)
	authGroup.GET("/api/session/:id/summary", server.GetSessionSummary)
	authGroup.POST("/api/workout/logs", server.LogWorkoutSet)
	authGroup.POST("/api/sessions/:id/finish", server.FinishWorkoutSession)
	authGroup.GET("/api/workout/history", server.GetWorkoutHistory)
	authGroup.GET("/api/workout/history/:id", server.GetWorkoutHistoryDetail)
	authGroup.POST("/api/nutrition/meal_plan", server.CreateMealPlan)
	authGroup.POST("/api/meal_plans/generate", server.GenerateMealPlan)
	authGroup.GET("/api/nutrition/meal_plan", server.ListMealPlans)
	authGroup.GET("/api/nutrition/meal_plan/:id", server.GetMealPlanDetail)
	authGroup.POST("/api/nutrition/meal_plan/:id/current", server.SetCurrentMealPlan)
	authGroup.DELETE("/api/nutrition/meal_plan/:id", server.DeleteMealPlan)
	authGroup.PUT("/api/nutrition/meal_plan/:id/apply", server.ApplyMealPlan)
	authGroup.POST("/api/ai/plans/generate", server.GenerateAIPlan)
	authGroup.GET("/api/ai/plans", server.ListAIPlans)
	authGroup.GET("/api/ai/plans/current", server.GetCurrentAIPlan)
	authGroup.GET("/api/ai/plans/:id/calendar", server.GetAIPlanCalendar)
	authGroup.POST("/api/ai/plans/:id/current", server.SetCurrentAIPlan)
	authGroup.POST("/api/ai/plans/:id/adjust", server.AdjustAIPlan)
	authGroup.POST("/api/nutrition/analyze_photo", server.AnalyzeNutritionPhoto)

	// Workout-tracking service routes
	authGroup.POST("/api/workout-tracking/login", server.WorkoutServiceLogin)
	authGroup.GET("/api/workout-tracking/exercise-config", server.GetWorkoutExerciseConfig)
	authGroup.POST("/api/workout-tracking/sessions", server.UpsertWorkoutSession)
	authGroup.GET("/api/workout-tracking/sessions/sync", server.SyncWorkoutSessions)
	authGroup.GET("/api/workout-tracking/live-url", server.GetWorkoutLiveWSURL)
	authGroup.GET("/api/nutrition/diary", server.GetDailyDiary)
	authGroup.PUT("/api/nutrition/consume/:id", server.ConsumePlannedLog)
	authGroup.POST("/api/nutrition/log_food", server.CreateManualNutritionLog)

	authGroup.GET("/api/connections", server.GetConnections)
	authGroup.GET("/api/connections/requests", server.GetPendingRequests)
	authGroup.POST("/api/connections/request", server.InitiateConnection)
	authGroup.PUT("/api/connections/:user_id/accept", server.AcceptConnection)
	authGroup.PUT("/api/connections/:user_id/reject", server.RejectConnection)
	authGroup.DELETE("/api/connections/:user_id", server.DisconnectConnection)
	authGroup.DELETE("/api/connections/:user_id/request", server.CancelConnectionRequest)
	authGroup.GET("/api/chat/conversations", server.ListDirectConversations)
	authGroup.GET("/api/chat/conversations/:id/messages", server.GetDirectConversationMessages)
	authGroup.POST("/api/chat/conversations/direct", server.CreateDirectConversation)
	authGroup.POST("/api/chat/conversations/:id/messages", server.CreateDirectMessage)
	authGroup.POST("/api/chat/conversations/:id/read", server.MarkDirectConversationRead)

	// Heroes & Store
	adminGroup.POST("/api/admin/heroes/setup", server.AdminInitHeroUpload)
	adminGroup.POST("/api/admin/heroes", server.AdminFinalizeHero)
	adminGroup.POST("/api/admin/heroes/skills", server.AdminCreateHeroSkill)
	adminGroup.POST("/api/admin/store/init", server.AdminInitializeStoreItem)
	adminGroup.POST("/api/admin/store", server.AdminCreateStoreItem)
	adminGroup.PUT("/api/admin/store/:uuid", server.AdminUpdateStoreItem)
	adminGroup.DELETE("/api/admin/store/:uuid", server.AdminDeleteStoreItem)
	adminGroup.POST("/api/admin/store/:uuid/upload", server.AdminInitStoreItemUpload)
	adminGroup.POST("/api/admin/challenges", server.AdminCreateChallenge)

	authGroup.GET("/api/heroes", server.ListHeroes)
	authGroup.GET("/api/heroes/:id", server.GetHeroDetail)
	authGroup.GET("/api/user/heroes", server.ListUserHeroes)
	authGroup.GET("/api/user/heroes/:id", server.GetUserHeroDetail)
	authGroup.POST("/api/user/heroes/unlock", server.UnlockUserHero)
	authGroup.POST("/api/user/heroes/upgrade", server.UpgradeUserHero)
	authGroup.GET("/api/store", server.ListStoreItems)
	authGroup.POST("/api/store/redeem", server.RedeemStoreItem)
	authGroup.GET("/api/challenges/:id/raid", server.ConnectToRaid)

	// Professional Application Routes
	authGroup.POST("/api/pro/apply", server.ApplyForProfessionalRole)
	authGroup.GET("/api/pro/my-application", server.GetMyApplicationStatus)

	// Staff/Admin Routes
	staffGroup := authGroup.Group("/", RoleMiddleware(db.UserRoleSTAFF, db.UserRoleADMIN))
	staffGroup.GET("/api/pro/applications", server.ListProfessionalApplications)
	staffGroup.POST("/api/pro/applications/:id/review", server.ReviewProfessionalApplication)

	server.router = router
}

func (server *Server) Start(address string) error {
	return server.router.Run(address)
}

func (server *Server) Router() *gin.Engine {
	return server.router
}

func (server *Server) TokenMaker() token.Maker {
	return server.tokenMaker
}

type PaymentService struct {
	Gateways map[string]payment.Gateway
	VNPay    *vnpay.Gateway
	PayOS    *payos.Gateway
}

func (server *Server) emailWorker() {
	for payload := range server.util.mailChan {
		err := server.util.mailer.SendEmail(payload.Subject, payload.Content, payload.To, nil, nil, nil)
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
