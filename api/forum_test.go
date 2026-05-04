package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"reflect"
	"testing"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestServer_CreateForum(t *testing.T) {
	tests := []struct {
		name          string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"name":        "Fitness",
				"description": "General fitness discussion",
			},
			buildStubs: func(store *mockAdminStore) {
				store.createForumFn = func(ctx context.Context, arg db.CreateForumParams) (db.Forum, error) {
					return db.Forum{
						ID:          1,
						Name:        arg.Name,
						Description: arg.Description,
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
		{
			name: "InvalidBody",
			body: gin.H{
				"description": "Missing name",
			},
			buildStubs: func(store *mockAdminStore) {
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "InternalError",
			body: gin.H{
				"name": "Fitness",
			},
			buildStubs: func(store *mockAdminStore) {
				store.createForumFn = func(ctx context.Context, arg db.CreateForumParams) (db.Forum, error) {
					return db.Forum{}, sql.ErrConnDone
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tt.body)
			require.NoError(t, err)

			url := "/api/forum/create"
			request, err := http.NewRequest(http.MethodPost, url, bytes.NewReader(data))
			require.NoError(t, err)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request

			server.CreateForum(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_ListForums(t *testing.T) {
	tests := []struct {
		name          string
		query         string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:  "OK",
			query: "page=1&page_size=10",
			buildStubs: func(store *mockAdminStore) {
				store.listForumFn = func(ctx context.Context, arg db.ListForumParams) ([]db.Forum, error) {
					return []db.Forum{{ID: 1, Name: "Forum 1"}}, nil
				}
				store.countForumsFn = func(ctx context.Context) (int64, error) {
					return 1, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:  "InvalidPage",
			query: "page=0",
			buildStubs: func(store *mockAdminStore) {
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/forums?%s", tt.query)
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request

			server.ListForums(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_UpdateForum(t *testing.T) {
	tests := []struct {
		name          string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"id":   1,
				"name": "Updated Fitness",
			},
			buildStubs: func(store *mockAdminStore) {
				store.getForumByIdFn = func(ctx context.Context, id int32) (db.Forum, error) {
					return db.Forum{ID: 1}, nil
				}
				store.updateForumFn = func(ctx context.Context, arg db.UpdateForumParams) (db.Forum, error) {
					return db.Forum{ID: arg.ID, Name: arg.Name}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "NotFound",
			body: gin.H{
				"id":   99,
				"name": "Updated Fitness",
			},
			buildStubs: func(store *mockAdminStore) {
				store.getForumByIdFn = func(ctx context.Context, id int32) (db.Forum, error) {
					return db.Forum{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tt.body)
			require.NoError(t, err)

			request, err := http.NewRequest(http.MethodPut, "/api/forum/update", bytes.NewReader(data))
			require.NoError(t, err)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request

			server.UpdateForum(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_DeleteForum(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.DeleteForum(tt.args.ctx)
		})
	}
}

func TestServer_CreatePost(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.CreatePost(tt.args.ctx)
		})
	}
}

func TestServer_CreateComment(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.CreateComment(tt.args.ctx)
		})
	}
}

func TestServer_GetPostByForum(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.GetPostByForum(tt.args.ctx)
		})
	}
}

func TestServer_GetCommentByPost(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.GetCommentByPost(tt.args.ctx)
		})
	}
}

func TestServer_ReactPost(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.ReactPost(tt.args.ctx)
		})
	}
}

func TestServer_UnreactPost(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.UnreactPost(tt.args.ctx)
		})
	}
}

func TestServer_ReactComment(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.ReactComment(tt.args.ctx)
		})
	}
}

func TestServer_UnreactComment(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.UnreactComment(tt.args.ctx)
		})
	}
}

func Test_buildReactionData(t *testing.T) {
	type args struct {
		targetType   string
		targetID     int32
		userReaction string
		likeCount    int32
		dislikeCount int32
	}
	tests := []struct {
		name string
		args args
		want map[string]interface{}
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := buildReactionData(tt.args.targetType, tt.args.targetID, tt.args.userReaction, tt.args.likeCount, tt.args.dislikeCount); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("buildReactionData() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_normalizeUserReaction(t *testing.T) {
	type args struct {
		raw string
	}
	tests := []struct {
		name string
		args args
		want *string
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := normalizeUserReaction(tt.args.raw); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("normalizeUserReaction() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_parseImageURLs(t *testing.T) {
	type args struct {
		raw json.RawMessage
	}
	tests := []struct {
		name string
		args args
		want []string
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := parseImageURLs(tt.args.raw); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("parseImageURLs() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_sanitizeImageURLs(t *testing.T) {
	type args struct {
		input []string
	}
	tests := []struct {
		name string
		args args
		want []string
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := sanitizeImageURLs(tt.args.input); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("sanitizeImageURLs() = %v, want %v", got, tt.want)
			}
		})
	}
}
