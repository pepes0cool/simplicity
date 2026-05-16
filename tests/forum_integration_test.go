package tests

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/pepes0cool/simplicity/api"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
)

func TestForumLifecycle(t *testing.T) {
	// 1. Create Admin and User
	adminToken, _ := createTestUser(t, "admin_forum@example.com", db.UserRoleADMIN)
	userToken, user := createTestUser(t, "user_forum@example.com", db.UserRoleUSER)

	// 2. Admin creates a forum
	createForumReq := api.CreateForumRequest{
		Name:        "General Fitness",
		Description: "A place for general fitness discussion",
	}
	recorder := httptest.NewRecorder()
	body, _ := json.Marshal(createForumReq)
	req, _ := http.NewRequest(http.MethodPost, "/api/forum/create", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+adminToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	var forumRes api.ResponseAPI
	err := json.Unmarshal(recorder.Body.Bytes(), &forumRes)
	require.NoError(t, err)
	forumID := int32(forumRes.Data["forum"].(map[string]interface{})["id"].(float64))

	// Verify Forum in DB
	dbForum, err := testStore.GetForumById(context.Background(), forumID)
	require.NoError(t, err)
	require.Equal(t, createForumReq.Name, dbForum.Name)
	require.Equal(t, createForumReq.Description, dbForum.Description.String)

	// 3. User lists forums
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, "/api/forums?page=1", nil)
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// 4. User creates a post
	createPostReq := api.CreatePostRequest{
		Title:   "How to start?",
		Content: "I'm new here, any tips?",
	}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(createPostReq)
	req, _ = http.NewRequest(http.MethodPost, fmt.Sprintf("/api/forum/%d/posts", forumID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var postRes api.ResponseAPI
	err = json.Unmarshal(recorder.Body.Bytes(), &postRes)
	require.NoError(t, err)
	postID := int32(postRes.Data["post"].(map[string]interface{})["id"].(float64))

	// 5. User creates a comment
	createCommentReq := api.CreateCommentRequest{
		Content: "Welcome! Just start slow.",
	}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(createCommentReq)
	req, _ = http.NewRequest(http.MethodPost, fmt.Sprintf("/api/post/%d/comments", postID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var commentRes api.ResponseAPI
	err = json.Unmarshal(recorder.Body.Bytes(), &commentRes)
	require.NoError(t, err)
	commentID := int32(commentRes.Data["comment"].(map[string]interface{})["id"].(float64))

	// 6. User reacts to post
	reactReq := struct {
		Reaction string `json:"reaction"`
	}{Reaction: "LIKE"}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(reactReq)
	req, _ = http.NewRequest(http.MethodPut, fmt.Sprintf("/api/post/%d/reaction", postID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// Verify Post Reaction in DB
	dbPostReact, err := testStore.GetPostReactionSummary(context.Background(), db.GetPostReactionSummaryParams{
		ID:     postID,
		UserID: user.ID,
	})
	require.NoError(t, err)
	require.Equal(t, reactReq.Reaction, dbPostReact.UserReaction.String)

	// 7. User reacts to comment
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(reactReq)
	req, _ = http.NewRequest(http.MethodPut, fmt.Sprintf("/api/comment/%d/reaction", commentID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// Verify Comment Reaction in DB
	dbCommentReact, err := testStore.GetCommentReactionSummary(context.Background(), db.GetCommentReactionSummaryParams{
		ID:     commentID,
		UserID: user.ID,
	})
	require.NoError(t, err)
	require.Equal(t, reactReq.Reaction, dbCommentReact.UserReaction.String)
}

func createTestUser(t *testing.T, email string, role db.UserRole) (string, db.User) {
	user, err := testStore.CreateUser(context.Background(), db.CreateUserParams{
		FirstName:    "Test",
		LastName:     "User",
		Email:        email,
		PasswordHash: "hashed",
		Gender:       "other",
		DateOfBirth:  time.Now(),
		HeightCm:     180,
		WeightKg:     75,
		Role:         role,
		Goals:        []db.UserGoal{db.UserGoalGENERALFITNESS},
		ActiveType:   db.ActiveTypeMODERATELYACTIVE,
	})
	require.NoError(t, err)

	token, err := testServer.TokenMaker().CreateToken(token.NewUserPayload(user), time.Hour)
	require.NoError(t, err)

	return token, user
}
