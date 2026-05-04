package api

import (
	"database/sql"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
)

func Test_withField(t *testing.T) {
	spec := &catalogErrorSpec{}
	opt := withField("test_field")
	opt(spec)
	require.Equal(t, "test_field", spec.Field)
}

func Test_withRetryable(t *testing.T) {
	spec := &catalogErrorSpec{}
	opt := withRetryable(true)
	opt(spec)
	require.True(t, spec.Retryable)
}

func Test_writeCatalogError(t *testing.T) {
	gin.SetMode(gin.TestMode)
	w := httptest.NewRecorder()
	ctx, _ := gin.CreateTestContext(w)
	ctx.Request, _ = http.NewRequest(http.MethodGet, "/", nil)
	ctx.Request.Header.Set("X-Request-ID", "req-123")

	writeCatalogError(ctx, http.StatusBadRequest, "TEST_CODE", "test message", withField("test_field"))

	require.Equal(t, http.StatusBadRequest, w.Code)
	var body map[string]interface{}
	err := json.Unmarshal(w.Body.Bytes(), &body)
	require.NoError(t, err)
	require.Equal(t, false, body["success"])
	require.Equal(t, "TEST_CODE", body["error_code"])
	require.Equal(t, "test message", body["message"])
	require.Equal(t, "test_field", body["field"])
	require.Equal(t, "req-123", body["request_id"])
}

func Test_writeResolvedError(t *testing.T) {
	gin.SetMode(gin.TestMode)
	w := httptest.NewRecorder()
	ctx, _ := gin.CreateTestContext(w)
	ctx.Request, _ = http.NewRequest(http.MethodGet, "/", nil)

	writeResolvedError(ctx, http.StatusNotFound, sql.ErrNoRows)

	require.Equal(t, http.StatusNotFound, w.Code)
	var body map[string]interface{}
	err := json.Unmarshal(w.Body.Bytes(), &body)
	require.NoError(t, err)
	require.Equal(t, "RESOURCE_NOT_FOUND", body["error_code"])
}

func Test_errorResponse(t *testing.T) {
	got := errorResponse(sql.ErrNoRows)
	require.Equal(t, false, got["success"])
	require.Equal(t, "RESOURCE_NOT_FOUND", got["error_code"])
}

func Test_buildCatalogErrorPayload(t *testing.T) {
	spec := catalogErrorSpec{
		Code:      "CODE",
		Message:   "MSG",
		Field:     "FLD",
		Retryable: true,
	}
	got := buildCatalogErrorPayload(spec, "RID")
	require.Equal(t, false, got["success"])
	require.Equal(t, "CODE", got["error_code"])
	require.Equal(t, "MSG", got["message"])
	require.Equal(t, "FLD", got["field"])
	require.Equal(t, true, got["retryable"])
	require.Equal(t, "RID", got["request_id"])
}

func Test_resolveCatalogError(t *testing.T) {
	tests := []struct {
		name string
		err  error
		want catalogErrorSpec
	}{
		{
			name: "NilError",
			err:  nil,
			want: catalogErrorSpec{
				Code:      "INTERNAL_SERVER_ERROR",
				Message:   "Something went wrong on our side. Please try again later.",
				Retryable: true,
			},
		},
		{
			name: "AuthRequired",
			err:  errAuthRequired,
			want: catalogErrorSpec{
				Code:    "AUTH_ACCESS_TOKEN_MISSING",
				Message: "You need to sign in to continue.",
			},
		},
		{
			name: "InvalidToken",
			err:  token.ErrInvalidToken,
			want: catalogErrorSpec{
				Code:    "AUTH_ACCESS_TOKEN_INVALID",
				Message: "Your session is invalid. Please sign in again.",
			},
		},
		{
			name: "ExpiredToken",
			err:  token.ErrExpiredToken,
			want: catalogErrorSpec{
				Code:    "AUTH_ACCESS_TOKEN_EXPIRED",
				Message: "Your session has expired. Please sign in again.",
			},
		},
		{
			name: "NoRows",
			err:  sql.ErrNoRows,
			want: catalogErrorSpec{
				Code:    "RESOURCE_NOT_FOUND",
				Message: "The requested resource was not found.",
			},
		},
		{
			name: "GenericError",
			err:  errors.New("generic"),
			want: catalogErrorSpec{
				Code:      "INTERNAL_SERVER_ERROR",
				Message:   "Something went wrong on our side. Please try again later.",
				Retryable: true,
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := resolveCatalogError(tt.err)
			require.Equal(t, tt.want, got)
		})
	}
}

func Test_requestIDFromContext(t *testing.T) {
	gin.SetMode(gin.TestMode)
	w := httptest.NewRecorder()
	ctx, _ := gin.CreateTestContext(w)
	ctx.Request, _ = http.NewRequest(http.MethodGet, "/", nil)
	ctx.Request.Header.Set("X-Request-ID", " req-123 ")

	require.Equal(t, "req-123", requestIDFromContext(ctx))
}

func Test_toSnakeCase(t *testing.T) {
	tests := []struct {
		name  string
		value string
		want  string
	}{
		{"Empty", "", ""},
		{"SingleWord", "FirstName", "first_name"},
		{"AlreadySnake", "last_name", "last_name"},
		{"Acronym", "URL", "u_r_l"},
		{"Lowercase", "email", "email"},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			require.Equal(t, tt.want, toSnakeCase(tt.value))
		})
	}
}
