package api

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	token2 "github.com/pepes0cool/simplicity/token"
)

func newTestContext(method, target string) (*gin.Context, *httptest.ResponseRecorder) {
	rec := httptest.NewRecorder()
	ctx, _ := gin.CreateTestContext(rec)
	ctx.Request = httptest.NewRequest(method, target, nil)
	return ctx, rec
}

func decodeJSONMap(t *testing.T, rec *httptest.ResponseRecorder) map[string]interface{} {
	t.Helper()
	var body map[string]interface{}
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatalf("unmarshal response failed: %v", err)
	}
	return body
}

func requireErrorField(t *testing.T, rec *httptest.ResponseRecorder, status int, field string) {
	t.Helper()
	if rec.Code != status {
		t.Fatalf("unexpected status: got %d want %d", rec.Code, status)
	}
	body := decodeJSONMap(t, rec)
	if got := body["error_code"]; got != "BAD_REQUEST" {
		t.Fatalf("unexpected error_code: got %v want BAD_REQUEST", got)
	}
	if got := body["field"]; got != field {
		t.Fatalf("unexpected field: got %v want %s", got, field)
	}
}

func TestBuildPaginatedDataBounds(t *testing.T) {
	data := buildPaginatedData([]int{1, 2}, 0, 0, -1)
	if data["page"] != int64(1) {
		t.Fatalf("expected page=1, got %v", data["page"])
	}
	if data["page_size"] != int64(1) {
		t.Fatalf("expected page_size=1, got %v", data["page_size"])
	}
	if data["total"] != int64(0) {
		t.Fatalf("expected total=0, got %v", data["total"])
	}
	if data["total_pages"] != int64(0) {
		t.Fatalf("expected total_pages=0, got %v", data["total_pages"])
	}
	if data["has_next"] != false {
		t.Fatalf("expected has_next=false, got %v", data["has_next"])
	}
}

func TestParsePageAndSizeValidation(t *testing.T) {
	ctx, rec := newTestContext(http.MethodGet, "/api/challenges?page=0&page_size=20")
	_, _, ok := parsePageAndSize(ctx, 1, 20, 100)
	if ok {
		t.Fatalf("expected parsePageAndSize to fail for page=0")
	}
	requireErrorField(t, rec, http.StatusBadRequest, "page")

	ctx, rec = newTestContext(http.MethodGet, "/api/challenges?page=1&page_size=101")
	_, _, ok = parsePageAndSize(ctx, 1, 20, 100)
	if ok {
		t.Fatalf("expected parsePageAndSize to fail for page_size=101")
	}
	requireErrorField(t, rec, http.StatusBadRequest, "page_size")
}

func TestEnsureChallengeAcceptingActionDateWindow(t *testing.T) {
	now := time.Date(2026, 4, 1, 10, 0, 0, 0, time.UTC)

	ctx, rec := newTestContext(http.MethodPost, "/api/challenges/1/join")
	challenge := db.Challenge{
		ID:       1,
		IsActive: true,
		StartsAt: now.Add(2 * time.Hour),
		EndsAt:   now.Add(24 * time.Hour),
	}
	if ensureChallengeAcceptingAction(ctx, challenge, now) {
		t.Fatalf("expected challenge to be not started")
	}
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("unexpected status for not started challenge: %d", rec.Code)
	}
	body := decodeJSONMap(t, rec)
	if got := body["error_code"]; got != "CHALLENGE_NOT_STARTED" {
		t.Fatalf("unexpected code for not started: %v", got)
	}

	ctx, rec = newTestContext(http.MethodPost, "/api/challenges/1/checkin")
	challenge = db.Challenge{
		ID:       1,
		IsActive: true,
		StartsAt: now.Add(-48 * time.Hour),
		EndsAt:   now.Add(-2 * time.Hour),
	}
	if ensureChallengeAcceptingAction(ctx, challenge, now) {
		t.Fatalf("expected challenge to be ended")
	}
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("unexpected status for ended challenge: %d", rec.Code)
	}
	body = decodeJSONMap(t, rec)
	if got := body["error_code"]; got != "CHALLENGE_ENDED" {
		t.Fatalf("unexpected code for ended challenge: %v", got)
	}
}

func TestForumPaginationBoundaryValidation(t *testing.T) {
	server := &Server{}

	ctx, rec := newTestContext(http.MethodGet, "/api/forums?page=0")
	server.ListForums(ctx)
	requireErrorField(t, rec, http.StatusBadRequest, "page")

	ctx, rec = newTestContext(http.MethodGet, "/api/forums?page=1&page_size=0")
	server.ListForums(ctx)
	requireErrorField(t, rec, http.StatusBadRequest, "page_size")
}

func TestPostAndCommentPaginationBoundaryValidation(t *testing.T) {
	server := &Server{}
	payload := &token2.Payload{
		User: token2.UserPayload{
			ID:   99,
			Role: db.UserRoleUSER,
		},
	}

	ctx, rec := newTestContext(http.MethodGet, "/api/forum/1/posts?page=0")
	ctx.Params = gin.Params{{Key: "forum_id", Value: "1"}}
	ctx.Set(authorizationPayloadKey, payload)
	server.GetPostByForum(ctx)
	requireErrorField(t, rec, http.StatusBadRequest, "page")

	ctx, rec = newTestContext(http.MethodGet, "/api/post/1/comments?page=1&page_size=0")
	ctx.Params = gin.Params{{Key: "post_id", Value: "1"}}
	ctx.Set(authorizationPayloadKey, payload)
	server.GetCommentByPost(ctx)
	requireErrorField(t, rec, http.StatusBadRequest, "page_size")
}
