package api

import (
	"context"
	"database/sql"
	"encoding/json"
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
					ID:                2,
					FirstName:         "Nearby",
					LastName:          "User",
					ProfilePictureUrl: sql.NullString{String: "https://cdn.example.com/nearby.png", Valid: true},
					Email:             "nearby@example.com",
					Gender:            "female",
					Role:              db.UserRoleTRAINER,
					DistanceMeters:    sql.NullFloat64{Float64: 500, Valid: true},
					ConnectionStatus:  "NONE",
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

	var resp ResponseAPI
	err := json.Unmarshal(w.Body.Bytes(), &resp)
	require.NoError(t, err)

	items := resp.Data["items"].([]interface{})
	require.Len(t, items, 1)

	item := items[0].(map[string]interface{})
	require.EqualValues(t, 2, item["id"])
	require.Equal(t, "Nearby", item["first_name"])
	require.Equal(t, "User", item["last_name"])
	require.Equal(t, "https://cdn.example.com/nearby.png", item["profile_picture_url"])
	require.Equal(t, "TRAINER", item["role"])
	require.Equal(t, "NONE", item["connection_status"])

	// Test missing radius (should fail validation)
	req, _ = http.NewRequest(http.MethodGet, "/api/nearby?role=USER", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusBadRequest, w.Code)
}
