package api

import (
	"context"
	"database/sql"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestServer_ListExercise(t *testing.T) {
	gin.SetMode(gin.TestMode)

	exercises := []db.ListExercisesRow{
		{ID: "ex-1", Name: "Push Up", ImageUrl: "pushup.gif"},
	}

	store := &mockAdminStore{
		listExercisesFn: func(ctx context.Context, arg db.ListExercisesParams) ([]db.ListExercisesRow, error) {
			return exercises, nil
		},
	}

	server := &Server{store: store}
	w := httptest.NewRecorder()
	ctx, _ := gin.CreateTestContext(w)
	ctx.Request, _ = http.NewRequest(http.MethodGet, "/api/exercise?page=1", nil)

	server.ListExercise(ctx)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_GetExerciseInfo(t *testing.T) {
	gin.SetMode(gin.TestMode)

	t.Run("Success", func(t *testing.T) {
		exerciseID := "ex-1"
		store := &mockAdminStore{
			getExerciseInfoFn: func(ctx context.Context, id string) (db.GetExerciseInfoRow, error) {
				return db.GetExerciseInfoRow{
					ID:   id,
					Name: "Push Up",
				}, nil
			},
		}

		server := &Server{store: store}
		w := httptest.NewRecorder()
		ctx, _ := gin.CreateTestContext(w)
		ctx.Params = gin.Params{{Key: "id", Value: exerciseID}}
		ctx.Request, _ = http.NewRequest(http.MethodGet, "/api/exercise/"+exerciseID, nil)

		server.GetExerciseInfo(ctx)

		require.Equal(t, http.StatusOK, w.Code)
	})

	t.Run("NotFound", func(t *testing.T) {
		store := &mockAdminStore{
			getExerciseInfoFn: func(ctx context.Context, id string) (db.GetExerciseInfoRow, error) {
				return db.GetExerciseInfoRow{}, sql.ErrNoRows
			},
		}

		server := &Server{store: store}
		w := httptest.NewRecorder()
		ctx, _ := gin.CreateTestContext(w)
		ctx.Params = gin.Params{{Key: "id", Value: "missing"}}
		ctx.Request, _ = http.NewRequest(http.MethodGet, "/api/exercise/missing", nil)

		server.GetExerciseInfo(ctx)

		require.Equal(t, http.StatusNotFound, w.Code)
	})
}

func TestServer_GetExerciseGif(t *testing.T) {
	gin.SetMode(gin.TestMode)

	t.Run("Success", func(t *testing.T) {
		images := []db.GetExerciseImagesByIdRow{
			{ImageUrl: "img1.gif"},
		}
		store := &mockAdminStore{
			getExerciseImagesByIdFn: func(ctx context.Context, id string) ([]db.GetExerciseImagesByIdRow, error) {
				return images, nil
			},
		}

		server := &Server{store: store}
		w := httptest.NewRecorder()
		ctx, _ := gin.CreateTestContext(w)
		ctx.Params = gin.Params{{Key: "id", Value: "ex-1"}}
		ctx.Request, _ = http.NewRequest(http.MethodGet, "/api/exercise/ex-1/gif", nil)

		server.GetExerciseGif(ctx)

		require.Equal(t, http.StatusOK, w.Code)
	})
}
