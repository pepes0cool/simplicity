package api

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	token2 "github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
)

type cloudStorageMock struct{}

func (m *cloudStorageMock) GeneratePresignedURL(ctx context.Context, key string, contentType string, expires time.Duration) (string, string, error) {
	if strings.Contains(key, "error_trigger") {
		return "", "", fmt.Errorf("cloud storage error")
	}
	return "http://upload.url/" + key, "http://public.url/" + key, nil
}

func (m *cloudStorageMock) DeleteFile(ctx context.Context, key string) error {
	return nil
}

func (m *cloudStorageMock) DeleteByPrefix(ctx context.Context, prefix string) error {
	return nil
}

func TestServer_GeneratePresignedURLForUpload(t *testing.T) {
	user := db.User{
		ID:   1,
		Role: db.UserRoleUSER,
	}
	admin := db.User{
		ID:   2,
		Role: db.UserRoleADMIN,
	}

	tests := []struct {
		name          string
		user          *db.User
		queryParams   map[string]string
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "SuccessStandardAvatar",
			user: &user,
			queryParams: map[string]string{
				"filename":  "avatar.png",
				"file_type": "image/png",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp map[string]string
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.Contains(t, resp["upload_url"], "user/1/avatars/")
				require.Contains(t, resp["public_url"], "user/1/avatars/")
			},
		},
		{
			name: "SuccessAdminExercise",
			user: &admin,
			queryParams: map[string]string{
				"filename":    "pushup.png",
				"file_type":   "image/png",
				"upload_type": "exercise",
				"exercise_id": "pushup-123",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp map[string]string
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.Contains(t, resp["upload_url"], "static/exercises/pushup-123/pushup.png")
			},
		},
		{
			name: "ForbiddenExerciseForRegularUser",
			user: &user,
			queryParams: map[string]string{
				"filename":    "pushup.png",
				"file_type":   "image/png",
				"upload_type": "exercise",
				"exercise_id": "pushup-123",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name: "BadRequestMissingExerciseID",
			user: &admin,
			queryParams: map[string]string{
				"filename":    "pushup.png",
				"file_type":   "image/png",
				"upload_type": "exercise",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "UnsupportedMediaType",
			user: &user,
			queryParams: map[string]string{
				"filename":  "doc.pdf",
				"file_type": "application/pdf",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusUnsupportedMediaType, recorder.Code)
			},
		},
		{
			name: "Unauthorized",
			user: nil,
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusUnauthorized, recorder.Code)
			},
		},
		{
			name: "SuccessAdminBossSprite",
			user: &admin,
			queryParams: map[string]string{
				"filename":       "boss_idle.gif",
				"file_type":      "image/gif",
				"upload_type":    "boss_sprite",
				"boss_uuid":      "boss-uuid-123",
				"animation_type": "idle",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp map[string]string
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.Contains(t, resp["upload_url"], "static/bosses/boss-uuid-123/idle/")
			},
		},
		{
			name: "InvalidBossAnimationType",
			user: &admin,
			queryParams: map[string]string{
				"filename":       "boss_idle.gif",
				"file_type":      "image/gif",
				"upload_type":    "boss_sprite",
				"boss_uuid":      "boss-uuid-123",
				"animation_type": "jump", // invalid
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "SuccessAdminSoundtrack",
			user: &admin,
			queryParams: map[string]string{
				"filename":        "track.mp3",
				"file_type":       "audio/mpeg",
				"upload_type":     "soundtrack",
				"soundtrack_uuid": "track-uuid-123",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp map[string]string
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.Contains(t, resp["upload_url"], "static/soundtracks/track-uuid-123/")
			},
		},
		{
			name: "UnsupportedAudioType",
			user: &admin,
			queryParams: map[string]string{
				"filename":        "track.flac",
				"file_type":       "audio/flac",
				"upload_type":     "soundtrack",
				"soundtrack_uuid": "track-uuid-123",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusUnsupportedMediaType, recorder.Code)
			},
		},
		{
			name: "InvalidUploadType",
			user: &user,
			queryParams: map[string]string{
				"filename":    "file.png",
				"file_type":   "image/png",
				"upload_type": "invalid",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "SuccessAdminGlobalFood",
			user: &admin,
			queryParams: map[string]string{
				"filename":    "food.png",
				"file_type":   "image/png",
				"upload_type": "global_food",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp map[string]string
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.Contains(t, resp["upload_url"], "static/food/")
			},
		},
		{
			name: "SuccessAdminHeroSprite",
			user: &admin,
			queryParams: map[string]string{
				"filename":       "hero_attack.gif",
				"file_type":      "image/gif",
				"upload_type":    "hero_sprite",
				"hero_uuid":      "hero-uuid-123",
				"animation_type": "attack",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp map[string]string
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.Contains(t, resp["upload_url"], "static/heroes/hero-uuid-123/attack/")
			},
		},
		{
			name: "InternalServerErrorCloudFail",
			user: &user,
			queryParams: map[string]string{
				"filename":  "error_trigger", // logic in mock
				"file_type": "image/png",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "SuccessProfessionalLicense",
			user: &user,
			queryParams: map[string]string{
				"filename":    "license.png",
				"file_type":   "image/png",
				"upload_type": "professional_license",
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp map[string]string
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.Contains(t, resp["upload_url"], "user/1/professional/")
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			server := &Server{
				Cloud: &CloudOps{
					S3Storage: &cloudStorageMock{},
				},
			}

			recorder := httptest.NewRecorder()
			ctx, _ := gin.CreateTestContext(recorder)

			if tt.user != nil {
				payload := &token2.Payload{
					User: token2.NewUserPayload(*tt.user),
				}
				ctx.Set(authorizationPayloadKey, payload)
			}

			req, _ := http.NewRequest(http.MethodGet, "/api/get_upload_url", nil)
			q := req.URL.Query()
			for k, v := range tt.queryParams {
				q.Add(k, v)
			}
			req.URL.RawQuery = q.Encode()
			ctx.Request = req

			server.GeneratePresignedURLForUpload(ctx)

			tt.checkResponse(t, recorder)
		})
	}
}

func Test_extractObjectKey(t *testing.T) {
	tests := []struct {
		name   string
		rawUrl string
		want   string
	}{
		{
			name:   "FullURL",
			rawUrl: "https://bucket.r2.cloudflarestorage.com/my-bucket/path/to/object.png",
			want:   "my-bucket/path/to/object.png",
		},
		{
			name:   "PublicDomainURL",
			rawUrl: "https://public.domain.com/path/to/object.png",
			want:   "path/to/object.png",
		},
		{
			name:   "PathOnlyWithSlash",
			rawUrl: "/path/to/object.png",
			want:   "path/to/object.png",
		},
		{
			name:   "PathOnlyWithoutSlash",
			rawUrl: "path/to/object.png",
			want:   "path/to/object.png",
		},
		{
			name:   "Empty",
			rawUrl: "",
			want:   "",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := extractObjectKey(tt.rawUrl); got != tt.want {
				t.Errorf("extractObjectKey() = %v, want %v", got, tt.want)
			}
		})
	}
}
