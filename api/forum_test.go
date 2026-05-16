package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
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
	tests := []struct {
		name          string
		id            string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			id:   "1",
			buildStubs: func(store *mockAdminStore) {
				store.getForumByIdFn = func(ctx context.Context, id int32) (db.Forum, error) {
					return db.Forum{ID: 1}, nil
				}
				store.deleteForumFn = func(ctx context.Context, id int32) error {
					return nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "InvalidID",
			id:   "abc",
			buildStubs: func(store *mockAdminStore) {
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "NotFound",
			id:   "99",
			buildStubs: func(store *mockAdminStore) {
				store.getForumByIdFn = func(ctx context.Context, id int32) (db.Forum, error) {
					return db.Forum{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
		{
			name: "InternalError",
			id:   "1",
			buildStubs: func(store *mockAdminStore) {
				store.getForumByIdFn = func(ctx context.Context, id int32) (db.Forum, error) {
					return db.Forum{ID: 1}, nil
				}
				store.deleteForumFn = func(ctx context.Context, id int32) error {
					return sql.ErrConnDone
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

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Params = []gin.Param{{Key: "id", Value: tt.id}}
			ctx.Request = httptest.NewRequest(http.MethodDelete, "/api/forum/"+tt.id, nil)

			server.DeleteForum(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_CreatePost(t *testing.T) {
	user := db.User{ID: 1}
	forumID := int32(1)

	tests := []struct {
		name          string
		forumID       string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:    "OK",
			forumID: "1",
			body: gin.H{
				"title":   "New Post",
				"content": "Post content",
				"images":  []string{"http://image.url"},
			},
			buildStubs: func(store *mockAdminStore) {
				store.getForumByIdFn = func(ctx context.Context, id int32) (db.Forum, error) {
					return db.Forum{ID: forumID}, nil
				}
				store.getUserByIdFn = func(ctx context.Context, id int32) (db.User, error) {
					return user, nil
				}
				store.getRecentDuplicatePostFn = func(ctx context.Context, arg db.GetRecentDuplicatePostParams) (db.ForumPost, error) {
					return db.ForumPost{}, sql.ErrNoRows
				}
				store.createPostTxFn = func(ctx context.Context, arg db.CreatePostTxParams) (db.CreatePostTxResult, error) {
					return db.CreatePostTxResult{
						Post:   db.ForumPost{ID: 1, Title: arg.Title},
						Images: []db.PostCommentImage{{ID: 1, ImageUrl: "http://image.url"}},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:    "DuplicatePost",
			forumID: "1",
			body: gin.H{
				"title":   "New Post",
				"content": "Post content",
			},
			buildStubs: func(store *mockAdminStore) {
				store.getForumByIdFn = func(ctx context.Context, id int32) (db.Forum, error) {
					return db.Forum{ID: forumID}, nil
				}
				store.getUserByIdFn = func(ctx context.Context, id int32) (db.User, error) {
					return user, nil
				}
				store.getRecentDuplicatePostFn = func(ctx context.Context, arg db.GetRecentDuplicatePostParams) (db.ForumPost, error) {
					return db.ForumPost{ID: 1, Title: arg.Title}, nil
				}
				store.listImagesByTargetFn = func(ctx context.Context, arg db.ListImagesByTargetParams) ([]db.ListImagesByTargetRow, error) {
					return []db.ListImagesByTargetRow{}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				require.Contains(t, recorder.Body.String(), "post created successfully")
			},
		},
		{
			name:    "ForumNotFound",
			forumID: "99",
			body:    gin.H{"title": "a", "content": "b"},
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

			data, _ := json.Marshal(tt.body)
			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Params = []gin.Param{{Key: "forum_id", Value: tt.forumID}}
			ctx.Request = httptest.NewRequest(http.MethodPost, "/api/forums/"+tt.forumID+"/posts", bytes.NewReader(data))
			ctx.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})

			server.CreatePost(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_CreateComment(t *testing.T) {
	user := db.User{ID: 1}
	postID := int32(1)

	tests := []struct {
		name          string
		postID        string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:   "OK",
			postID: "1",
			body: gin.H{
				"content": "Comment content",
			},
			buildStubs: func(store *mockAdminStore) {
				store.getPostByIdFn = func(ctx context.Context, id int32) (db.ForumPost, error) {
					return db.ForumPost{ID: postID}, nil
				}
				store.getUserByIdFn = func(ctx context.Context, id int32) (db.User, error) {
					return user, nil
				}
				store.getRecentDuplicateCommentFn = func(ctx context.Context, arg db.GetRecentDuplicateCommentParams) (db.ForumComment, error) {
					return db.ForumComment{}, sql.ErrNoRows
				}
				store.createCommentTxFn = func(ctx context.Context, arg db.CreateCommentTxParams) (db.CreateCommentTxResult, error) {
					return db.CreateCommentTxResult{
						Comment: db.ForumComment{ID: 1, Content: arg.Content},
						Images:  []db.PostCommentImage{},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:   "PostNotFound",
			postID: "99",
			body:   gin.H{"content": "a"},
			buildStubs: func(store *mockAdminStore) {
				store.getPostByIdFn = func(ctx context.Context, id int32) (db.ForumPost, error) {
					return db.ForumPost{}, sql.ErrNoRows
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

			data, _ := json.Marshal(tt.body)
			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Params = []gin.Param{{Key: "post_id", Value: tt.postID}}
			ctx.Request = httptest.NewRequest(http.MethodPost, "/api/posts/"+tt.postID+"/comments", bytes.NewReader(data))
			ctx.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})

			server.CreateComment(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_GetPostByForum(t *testing.T) {
	user := db.User{ID: 1}
	forumID := int32(1)

	tests := []struct {
		name          string
		forumID       string
		query         string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:    "OK",
			forumID: "1",
			query:   "page=1&page_size=10",
			buildStubs: func(store *mockAdminStore) {
				store.getForumByIdFn = func(ctx context.Context, id int32) (db.Forum, error) {
					return db.Forum{ID: forumID}, nil
				}
				store.listPostInForumFn = func(ctx context.Context, arg db.ListPostInForumParams) ([]db.ListPostInForumRow, error) {
					return []db.ListPostInForumRow{{ID: 1, Title: "Post 1"}}, nil
				}
				store.countPostsInForumFn = func(ctx context.Context, id int32) (int64, error) {
					return 1, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:    "ForumNotFound",
			forumID: "99",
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

			url := fmt.Sprintf("/api/forum/%s/posts?%s", tt.forumID, tt.query)
			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Params = []gin.Param{{Key: "forum_id", Value: tt.forumID}}
			ctx.Request = httptest.NewRequest(http.MethodGet, url, nil)
			ctx.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})

			server.GetPostByForum(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_GetCommentByPost(t *testing.T) {
	user := db.User{ID: 1}
	postID := int32(1)

	tests := []struct {
		name          string
		postID        string
		query         string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:   "OK",
			postID: "1",
			query:  "page=1&page_size=10",
			buildStubs: func(store *mockAdminStore) {
				store.getPostByIdFn = func(ctx context.Context, id int32) (db.ForumPost, error) {
					return db.ForumPost{ID: postID}, nil
				}
				store.listCommentByPostFn = func(ctx context.Context, arg db.ListCommentByPostParams) ([]db.ListCommentByPostRow, error) {
					return []db.ListCommentByPostRow{{ID: 1, Content: "Comment 1"}}, nil
				}
				store.countCommentsByPostFn = func(ctx context.Context, id int32) (int64, error) {
					return 1, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:   "PostNotFound",
			postID: "99",
			buildStubs: func(store *mockAdminStore) {
				store.getPostByIdFn = func(ctx context.Context, id int32) (db.ForumPost, error) {
					return db.ForumPost{}, sql.ErrNoRows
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

			url := fmt.Sprintf("/api/post/%s/comments?%s", tt.postID, tt.query)
			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Params = []gin.Param{{Key: "post_id", Value: tt.postID}}
			ctx.Request = httptest.NewRequest(http.MethodGet, url, nil)
			ctx.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})

			server.GetCommentByPost(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_ReactPost(t *testing.T) {
	user := db.User{ID: 1}
	postID := int32(1)

	tests := []struct {
		name          string
		postID        string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:   "OK",
			postID: "1",
			body:   gin.H{"reaction": "LIKE"},
			buildStubs: func(store *mockAdminStore) {
				store.getPostByIdFn = func(ctx context.Context, id int32) (db.ForumPost, error) {
					return db.ForumPost{ID: postID}, nil
				}
				store.upsertPostReactionFn = func(ctx context.Context, arg db.UpsertPostReactionParams) (db.Reaction, error) {
					return db.Reaction{}, nil
				}
				store.getPostReactionSummaryFn = func(ctx context.Context, arg db.GetPostReactionSummaryParams) (db.GetPostReactionSummaryRow, error) {
					return db.GetPostReactionSummaryRow{
						TargetType:   "POST",
						TargetID:     postID,
						UserReaction: sql.NullString{String: "LIKE", Valid: true},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:   "InvalidReaction",
			postID: "1",
			body:   gin.H{"reaction": "INVALID"},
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

			data, _ := json.Marshal(tt.body)
			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Params = []gin.Param{{Key: "post_id", Value: tt.postID}}
			ctx.Request = httptest.NewRequest(http.MethodPut, "/api/post/"+tt.postID+"/reaction", bytes.NewReader(data))
			ctx.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})

			server.ReactPost(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_UnreactPost(t *testing.T) {
	user := db.User{ID: 1}
	postID := int32(1)

	tests := []struct {
		name          string
		postID        string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:   "OK",
			postID: "1",
			buildStubs: func(store *mockAdminStore) {
				store.getPostByIdFn = func(ctx context.Context, id int32) (db.ForumPost, error) {
					return db.ForumPost{ID: postID}, nil
				}
				store.deletePostReactionFn = func(ctx context.Context, arg db.DeletePostReactionParams) error {
					return nil
				}
				store.getPostReactionSummaryFn = func(ctx context.Context, arg db.GetPostReactionSummaryParams) (db.GetPostReactionSummaryRow, error) {
					return db.GetPostReactionSummaryRow{
						TargetType:   "POST",
						TargetID:     postID,
						UserReaction: sql.NullString{String: "", Valid: false},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Params = []gin.Param{{Key: "post_id", Value: tt.postID}}
			ctx.Request = httptest.NewRequest(http.MethodDelete, "/api/post/"+tt.postID+"/reaction", nil)
			ctx.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})

			server.UnreactPost(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_ReactComment(t *testing.T) {
	user := db.User{ID: 1}
	commentID := int32(1)

	tests := []struct {
		name          string
		commentID     string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:      "OK",
			commentID: "1",
			body:      gin.H{"reaction": "LIKE"},
			buildStubs: func(store *mockAdminStore) {
				store.getCommentByIdFn = func(ctx context.Context, id int32) (db.ForumComment, error) {
					return db.ForumComment{ID: commentID}, nil
				}
				store.upsertCommentReactionFn = func(ctx context.Context, arg db.UpsertCommentReactionParams) (db.Reaction, error) {
					return db.Reaction{}, nil
				}
				store.getCommentReactionSummaryFn = func(ctx context.Context, arg db.GetCommentReactionSummaryParams) (db.GetCommentReactionSummaryRow, error) {
					return db.GetCommentReactionSummaryRow{
						TargetType:   "COMMENT",
						TargetID:     commentID,
						UserReaction: sql.NullString{String: "LIKE", Valid: true},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			data, _ := json.Marshal(tt.body)
			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Params = []gin.Param{{Key: "comment_id", Value: tt.commentID}}
			ctx.Request = httptest.NewRequest(http.MethodPut, "/api/comment/"+tt.commentID+"/reaction", bytes.NewReader(data))
			ctx.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})

			server.ReactComment(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_UnreactComment(t *testing.T) {
	user := db.User{ID: 1}
	commentID := int32(1)

	tests := []struct {
		name          string
		commentID     string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:      "OK",
			commentID: "1",
			buildStubs: func(store *mockAdminStore) {
				store.getCommentByIdFn = func(ctx context.Context, id int32) (db.ForumComment, error) {
					return db.ForumComment{ID: commentID}, nil
				}
				store.deleteCommentReactionFn = func(ctx context.Context, arg db.DeleteCommentReactionParams) error {
					return nil
				}
				store.getCommentReactionSummaryFn = func(ctx context.Context, arg db.GetCommentReactionSummaryParams) (db.GetCommentReactionSummaryRow, error) {
					return db.GetCommentReactionSummaryRow{
						TargetType:   "COMMENT",
						TargetID:     commentID,
						UserReaction: sql.NullString{String: "", Valid: false},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Params = []gin.Param{{Key: "comment_id", Value: tt.commentID}}
			ctx.Request = httptest.NewRequest(http.MethodDelete, "/api/comment/"+tt.commentID+"/reaction", nil)
			ctx.Set(authorizationPayloadKey, &token.Payload{User: token.NewUserPayload(user)})

			server.UnreactComment(ctx)
			tt.checkResponse(t, recorder)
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
		{
			name: "Like",
			args: args{"POST", 1, "LIKE", 10, 2},
			want: map[string]interface{}{
				"target_type":   "POST",
				"target_id":     int32(1),
				"user_reaction": "LIKE",
				"like_count":    int32(10),
				"dislike_count": int32(2),
			},
		},
		{
			name: "None",
			args: args{"COMMENT", 2, "", 5, 1},
			want: map[string]interface{}{
				"target_type":   "COMMENT",
				"target_id":     int32(2),
				"user_reaction": nil,
				"like_count":    int32(5),
				"dislike_count": int32(1),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := buildReactionData(tt.args.targetType, tt.args.targetID, tt.args.userReaction, tt.args.likeCount, tt.args.dislikeCount)
			require.Equal(t, tt.want, got)
		})
	}
}

func Test_normalizeUserReaction(t *testing.T) {
	like := "LIKE"
	dislike := "DISLIKE"
	tests := []struct {
		name string
		raw  string
		want *string
	}{
		{"Empty", "", nil},
		{"Whitespace", "  ", nil},
		{"Like Lower", "like", &like},
		{"Like Upper", "LIKE", &like},
		{"Dislike Mixed", "dIsLiKe", &dislike},
		{"Invalid", "NONE", nil},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := normalizeUserReaction(tt.raw)
			require.Equal(t, tt.want, got)
		})
	}
}

func Test_parseImageURLs(t *testing.T) {
	tests := []struct {
		name string
		raw  json.RawMessage
		want []string
	}{
		{
			name: "StringArray",
			raw:  json.RawMessage(`["url1", "url2"]`),
			want: []string{"url1", "url2"},
		},
		{
			name: "ObjectArray",
			raw:  json.RawMessage(`[{"image_url": "url1"}, {"url": "url2"}]`),
			want: []string{"url1", "url2"},
		},
		{
			name: "Empty",
			raw:  json.RawMessage(``),
			want: []string{},
		},
		{
			name: "Invalid",
			raw:  json.RawMessage(`{}`),
			want: []string{},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := parseImageURLs(tt.raw)
			require.Equal(t, tt.want, got)
		})
	}
}

func Test_sanitizeImageURLs(t *testing.T) {
	tests := []struct {
		name  string
		input []string
		want  []string
	}{
		{
			name:  "Clean",
			input: []string{"url1", "url2"},
			want:  []string{"url1", "url2"},
		},
		{
			name:  "Dirty",
			input: []string{" url1 ", "", "url1", "url2 "},
			want:  []string{"url1", "url2"},
		},
		{
			name:  "Empty",
			input: []string{},
			want:  []string{},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := sanitizeImageURLs(tt.input)
			require.Equal(t, tt.want, got)
		})
	}
}
