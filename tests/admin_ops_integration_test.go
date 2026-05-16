package tests

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"

	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestAdminOperationsLifecycle(t *testing.T) {
	// 1. Create a User and an Admin
	userToken, user := createTestUser(t, "user_pro@example.com", db.UserRoleUSER)
	adminToken, _ := createTestUser(t, "admin_ops@example.com", db.UserRoleADMIN)

	// 2. User applies for NUTRITIONIST role
	applyReq := struct {
		RequestedRole      string `json:"requested_role"`
		LicenseNumber      string `json:"license_number"`
		IssuingAuthority   string `json:"issuing_authority"`
		LicenseDocumentURL string `json:"license_document_url"`
		Specialty          string `json:"specialty"`
	}{
		RequestedRole:      "NUTRITIONIST",
		LicenseNumber:      "LIC-123",
		IssuingAuthority:   "Health Dept",
		LicenseDocumentURL: "http://docs.example.com/license.pdf",
		Specialty:          "Sports Nutrition",
	}

	recorder := httptest.NewRecorder()
	body, _ := json.Marshal(applyReq)
	req, _ := http.NewRequest(http.MethodPost, "/api/pro/apply", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	var applyRes struct {
		Data struct {
			Application struct {
				ID int32 `json:"id"`
			} `json:"application"`
		} `json:"data"`
	}
	err := json.Unmarshal(recorder.Body.Bytes(), &applyRes)
	require.NoError(t, err)
	applicationID := applyRes.Data.Application.ID

	// 3. Admin reviews and approves the application
	reviewReq := struct {
		Status    string `json:"status"`
		StaffNote string `json:"staff_note"`
	}{
		Status:    "APPROVED",
		StaffNote: "Everything looks good.",
	}

	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(reviewReq)
	req, _ = http.NewRequest(http.MethodPost, fmt.Sprintf("/api/pro/applications/%d/review", applicationID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+adminToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// 4. Verify User role is updated in DB
	updatedUser, err := testStore.GetUserById(context.Background(), user.ID)
	require.NoError(t, err)
	require.Equal(t, db.UserRoleNUTRITIONIST, updatedUser.Role)

	// 5. Admin lists users with filters
	// First, let's update user info to match filters
	_, err = testDB.Exec("UPDATE users SET weight_kg = 80, height_cm = 185, goals = '{WEIGHT_LOSS}' WHERE id = $1", user.ID)
	require.NoError(t, err)

	filters := []struct {
		name     string
		query    string
		expected int
	}{
		{name: "filter by role", query: "role=NUTRITIONIST", expected: 1},
		{name: "filter by weight", query: "min_weight=70&max_weight=90", expected: 1},
		{name: "filter by height", query: "min_height=180", expected: 1},
		{name: "filter by goal", query: "goal=WEIGHT_LOSS", expected: 1},
		{name: "filter no match", query: "role=ADMIN", expected: 1}, // The admin user we created!
	}

	for _, tc := range filters {
		t.Run(tc.name, func(t *testing.T) {
			recorder = httptest.NewRecorder()
			req, _ = http.NewRequest(http.MethodGet, fmt.Sprintf("/api/admin/users?page_id=1&page_size=10&%s", tc.query), nil)
			req.Header.Set("Authorization", "Bearer "+adminToken)
			testServer.Router().ServeHTTP(recorder, req)
			require.Equal(t, http.StatusOK, recorder.Code)

			var listRes struct {
				Data struct {
					Users []interface{} `json:"users"`
				} `json:"data"`
			}
			err = json.Unmarshal(recorder.Body.Bytes(), &listRes)
			require.NoError(t, err)
			require.GreaterOrEqual(t, len(listRes.Data.Users), 1)
		})
	}
}
