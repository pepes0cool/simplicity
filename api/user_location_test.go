package api

import (
	"context"
	"database/sql"
	"net/http"
	"net/http/httptest"
	"testing"

	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestServer_FindNearbyUsers(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}

	store := &mockAdminStore{
		getUserLocationFn: func(ctx context.Context, userID int32) (db.GetUserLocationRow, error) {
			return db.GetUserLocationRow{
				Latitude:  sql.NullFloat64{Float64: 40.7128, Valid: true},
				Longitude: sql.NullFloat64{Float64: -74.0060, Valid: true},
			}, nil
		},
		findNearbyUsersFn: func(ctx context.Context, arg db.FindNearbyUsersParams) ([]db.FindNearbyUsersRow, error) {
			require.Equal(t, user.ID, arg.ExcludeUserID)
			return []db.FindNearbyUsersRow{
				{
					ID:        2,
					FirstName: "Nearby",
					LastName:  "User",
					DistanceMeters: sql.NullFloat64{Float64: 500, Valid: true},
				},
			}, nil
		},
	}

	router, token := newAdminTestRouter(t, store, &user)

	// Test with valid query params
	req, _ := http.NewRequest(http.MethodGet, "/api/nearby?radius_meters=1000&role=USER", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)

	// Test missing radius (should fail validation)
	req, _ = http.NewRequest(http.MethodGet, "/api/nearby?role=USER", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusBadRequest, w.Code)
}
