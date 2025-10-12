package db

import (
	"context"
	"database/sql"
)

type CreatePostTxParams struct {
	ForumID int32    `json:"forum_id"`
	UserID  int32    `json:"user_id"`
	Title   string   `json:"title"`
	Content string   `json:"content"`
	Images  []string `json:"images"`
}

type CreatePostTxResult struct {
	Post   ForumPost
	Images []PostCommentImage
}

func (store *SQLStore) CreatePostTx(ctx context.Context, arg CreatePostTxParams) (CreatePostTxResult, error) {
	var result CreatePostTxResult

	err := store.ExecTx(ctx, func(q *Queries) error {
		post, err := q.CreatePost(ctx, CreatePostParams{
			ForumID: arg.ForumID,
			UserID:  arg.UserID,
			Title:   arg.Title,
			Content: sql.NullString{String: arg.Content, Valid: arg.Content != ""},
		})
		if err != nil {
			return err
		}
		result.Post = post

		for _, url := range arg.Images {
			img, err := q.AddImage(ctx, AddImageParams{
				TargetType: "POST",
				TargetID:   post.ID,
				ImageUrl:   url,
			})
			if err != nil {
				return err
			}
			result.Images = append(result.Images, img)
		}

		return nil
	})

	return result, err
}

type CreateCommentTxParams struct {
	PostID  int32    `json:"post_id"`
	UserID  int32    `json:"user_id"`
	Content string   `json:"content"`
	Images  []string `json:"images"`
}

type CreateCommentTxResult struct {
	Comment ForumComment
	Images  []PostCommentImage
}

func (store *SQLStore) CreateCommentTx(ctx context.Context, arg CreateCommentTxParams) (CreateCommentTxResult, error) {
	var result CreateCommentTxResult

	err := store.ExecTx(ctx, func(q *Queries) error {
		var err error

		// Step 1: Create the comment
		result.Comment, err = q.CreateComment(ctx, CreateCommentParams{
			PostID:  arg.PostID,
			UserID:  arg.UserID,
			Content: arg.Content,
		})
		if err != nil {
			return err
		}
		for _, url := range arg.Images {
			img, err := q.AddImage(ctx, AddImageParams{
				TargetType: "COMMENT",
				TargetID:   result.Comment.ID,
				ImageUrl:   url,
			})
			if err != nil {
				return err
			}
			result.Images = append(result.Images, img)
		}

		return nil
	})
	return result, err
}
