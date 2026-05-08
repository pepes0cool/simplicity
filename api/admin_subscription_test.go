package api

import (
	"bytes"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	mockdb "github.com/pepes0cool/simplicity/db/mock"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/pepes0cool/simplicity/util"
	"github.com/stretchr/testify/require"
	"go.uber.org/mock/gomock"
)

func addAuthorization(
	t *testing.T,
	request *http.Request,
	tokenMaker token.Maker,
	authorizationType string,
	userID int32,
	role db.UserRole,
	duration time.Duration,
) {
	payload := token.NewUserPayload(db.User{
		ID:   userID,
		Role: role,
	})
	tokenStr, err := tokenMaker.CreateToken(payload, duration)
	require.NoError(t, err)

	authorizationHeader := fmt.Sprintf("%s %s", authorizationType, tokenStr)
	request.Header.Set("authorization", authorizationHeader)
}

func randomUser(t *testing.T) (db.User, string) {
	password := util.RandomString(6)
	hashedPassword, err := util.HashPassword(password)
	require.NoError(t, err)

	return db.User{
		ID:            int32(util.RandomInt(1, 1000)),
		FirstName:     util.RandomName(),
		LastName:      util.RandomName(),
		Email:         util.RandomEmail(),
		PasswordHash:  hashedPassword,
		Gender:        "MALE",
		DateOfBirth:   time.Now().Add(-time.Hour * 24 * 365 * 20),
		HeightCm:      180,
		WeightKg:      70,
		Role:          db.UserRoleUSER,
		EmailVerified: sql.NullBool{Bool: true, Valid: true},
		ActiveType:    "MODERATELY ACTIVE",
	}, password
}

func newAdminSubscriptionTestServer(t *testing.T, store db.Store) *Server {
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
	}

	router := gin.Default()
	authGroup := router.Group("/", AuthMiddleware(server))
	adminGroup := authGroup.Group("/", RoleMiddleware(db.UserRoleADMIN))
	adminGroup.POST("/api/admin/features", server.createFeature)
	adminGroup.GET("/api/admin/features", server.listFeatures)
	adminGroup.POST("/api/admin/plans", server.createPlan)
	adminGroup.GET("/api/admin/plans", server.listPlans)
	adminGroup.PUT("/api/admin/plans/:id", server.updatePlan)
	adminGroup.DELETE("/api/admin/plans/:id", server.deletePlan)

	server.router = router
	return server
}

func randomPlan() db.Plan {
	return db.Plan{
		ID:           int32(util.RandomInt(1, 1000)),
		Name:         util.RandomString(6),
		Price:        9.99,
		BillingCycle: "MONTHLY",
		Features:     []string{"feature1", "feature2"},
		CreatedAt:    sql.NullTime{Time: time.Now(), Valid: true},
		UpdatedAt:    sql.NullTime{Time: time.Now(), Valid: true},
	}
}

func TestCreatePlanAPI(t *testing.T) {
	plan := randomPlan()
	user, _ := randomUser(t)
	user.Role = db.UserRoleADMIN

	testCases := []struct {
		name          string
		body          gin.H
		setupAuth     func(t *testing.T, request *http.Request, tokenMaker token.Maker)
		buildStubs    func(store *mockdb.MockStore)
		checkResponse func(recoder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"name":          plan.Name,
				"price":         plan.Price,
				"billing_cycle": plan.BillingCycle,
				"features":      plan.Features,
			},
			setupAuth: func(t *testing.T, request *http.Request, tokenMaker token.Maker) {
				addAuthorization(t, request, tokenMaker, authorizationTypeBearer, user.ID, user.Role, time.Minute)
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().
					CheckSubscriptionFeaturesExist(gomock.Any(), gomock.Eq(plan.Features)).
					Times(1).
					Return(true, nil)

				arg := db.CreatePlanParams{
					Name:         plan.Name,
					Price:        plan.Price,
					BillingCycle: plan.BillingCycle,
					Features:     plan.Features,
				}
				store.EXPECT().
					CreatePlan(gomock.Any(), gomock.Eq(arg)).
					Times(1).
					Return(plan, nil)
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
		{
			name: "Unauthorized",
			body: gin.H{
				"name":          plan.Name,
				"price":         plan.Price,
				"billing_cycle": plan.BillingCycle,
				"features":      plan.Features,
			},
			setupAuth: func(t *testing.T, request *http.Request, tokenMaker token.Maker) {
				// No auth
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().
					CreatePlan(gomock.Any(), gomock.Any()).
					Times(0)
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusUnauthorized, recorder.Code)
			},
		},
		{
			name: "Forbidden",
			body: gin.H{
				"name":          plan.Name,
				"price":         plan.Price,
				"billing_cycle": plan.BillingCycle,
				"features":      plan.Features,
			},
			setupAuth: func(t *testing.T, request *http.Request, tokenMaker token.Maker) {
				addAuthorization(t, request, tokenMaker, authorizationTypeBearer, user.ID, db.UserRoleUSER, time.Minute)
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().
					CreatePlan(gomock.Any(), gomock.Any()).
					Times(0)
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			ctrl := gomock.NewController(t)
			defer ctrl.Finish()

			store := mockdb.NewMockStore(ctrl)
			tc.buildStubs(store)

			server := newAdminSubscriptionTestServer(t, store)
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tc.body)
			require.NoError(t, err)

			url := "/api/admin/plans"
			request, err := http.NewRequest(http.MethodPost, url, bytes.NewReader(data))
			require.NoError(t, err)

			tc.setupAuth(t, request, server.TokenMaker())
			server.Router().ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestListPlansAPI(t *testing.T) {
	plan := randomPlan()
	user, _ := randomUser(t)
	user.Role = db.UserRoleADMIN

	testCases := []struct {
		name          string
		query         string
		setupAuth     func(t *testing.T, request *http.Request, tokenMaker token.Maker)
		buildStubs    func(store *mockdb.MockStore)
		checkResponse func(recoder *httptest.ResponseRecorder)
	}{
		{
			name:  "OK",
			query: "?page_id=1&page_size=5",
			setupAuth: func(t *testing.T, request *http.Request, tokenMaker token.Maker) {
				addAuthorization(t, request, tokenMaker, authorizationTypeBearer, user.ID, user.Role, time.Minute)
			},
			buildStubs: func(store *mockdb.MockStore) {
				arg := db.ListPlansParams{
					Limit:  5,
					Offset: 0,
				}
				store.EXPECT().
					ListPlans(gomock.Any(), gomock.Eq(arg)).
					Times(1).
					Return([]db.Plan{plan}, nil)
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			ctrl := gomock.NewController(t)
			defer ctrl.Finish()

			store := mockdb.NewMockStore(ctrl)
			tc.buildStubs(store)

			server := newAdminSubscriptionTestServer(t, store)
			recorder := httptest.NewRecorder()

			url := "/api/admin/plans" + tc.query
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			tc.setupAuth(t, request, server.TokenMaker())
			server.Router().ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func randomFeature() db.SubscriptionFeature {
	return db.SubscriptionFeature{
		MachineName: util.RandomString(10),
		DisplayName: util.RandomString(10),
		Description: util.RandomString(20),
		CreatedAt:   sql.NullTime{Time: time.Now(), Valid: true},
	}
}

func TestCreateFeatureAPI(t *testing.T) {
	feature := randomFeature()
	user, _ := randomUser(t)
	user.Role = db.UserRoleADMIN

	testCases := []struct {
		name          string
		body          gin.H
		setupAuth     func(t *testing.T, request *http.Request, tokenMaker token.Maker)
		buildStubs    func(store *mockdb.MockStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"machine_name": feature.MachineName,
				"display_name": feature.DisplayName,
				"description":  feature.Description,
			},
			setupAuth: func(t *testing.T, request *http.Request, tokenMaker token.Maker) {
				addAuthorization(t, request, tokenMaker, authorizationTypeBearer, user.ID, user.Role, time.Minute)
			},
			buildStubs: func(store *mockdb.MockStore) {
				arg := db.CreateSubscriptionFeatureParams{
					MachineName: feature.MachineName,
					DisplayName: feature.DisplayName,
					Description: feature.Description,
				}
				store.EXPECT().
					CreateSubscriptionFeature(gomock.Any(), gomock.Eq(arg)).
					Times(1).
					Return(feature, nil)
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			ctrl := gomock.NewController(t)
			defer ctrl.Finish()

			store := mockdb.NewMockStore(ctrl)
			tc.buildStubs(store)

			server := newAdminSubscriptionTestServer(t, store)
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tc.body)
			require.NoError(t, err)

			url := "/api/admin/features"
			request, err := http.NewRequest(http.MethodPost, url, bytes.NewReader(data))
			require.NoError(t, err)

			tc.setupAuth(t, request, server.TokenMaker())
			server.Router().ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestListFeaturesAPI(t *testing.T) {
	feature := randomFeature()
	user, _ := randomUser(t)
	user.Role = db.UserRoleADMIN

	testCases := []struct {
		name          string
		setupAuth     func(t *testing.T, request *http.Request, tokenMaker token.Maker)
		buildStubs    func(store *mockdb.MockStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			setupAuth: func(t *testing.T, request *http.Request, tokenMaker token.Maker) {
				addAuthorization(t, request, tokenMaker, authorizationTypeBearer, user.ID, user.Role, time.Minute)
			},
			buildStubs: func(store *mockdb.MockStore) {
				store.EXPECT().
					ListSubscriptionFeatures(gomock.Any()).
					Times(1).
					Return([]db.SubscriptionFeature{feature}, nil)
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			ctrl := gomock.NewController(t)
			defer ctrl.Finish()

			store := mockdb.NewMockStore(ctrl)
			tc.buildStubs(store)

			server := newAdminSubscriptionTestServer(t, store)
			recorder := httptest.NewRecorder()

			url := "/api/admin/features"
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			tc.setupAuth(t, request, server.TokenMaker())
			server.Router().ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}
