package documentModel

import (
	"time"
)

type ResponseForum struct {
	Success bool   `json:"success" example:"true"`
	Message string `json:"message,omitempty" example:"Forum created successfully"`
	Data    struct {
		Forum ForumResponse `json:"forum"`
	} `json:"data"`
}

type ForumResponse struct {
	ID          int64   `json:"id" example:"1"`
	Name        string  `json:"name" example:"Basketball"`
	Description *string `json:"description,omitempty" example:"This is a basketball"`
}

type ResponseListForum struct {
	Success bool `json:"success" example:"true"`
	Data    struct {
		Forum []ListForumResponse `json:"forum"`
	} `json:"data"`
}

type ListForumResponse struct {
	ID          int64   `json:"id" example:"1"`
	Name        string  `json:"name" example:"Basketball"`
	Description *string `json:"description,omitempty" example:"This is a basketball"`
}

type UpdateForumResponse struct {
	Success bool   `json:"success"`
	Message string `json:"Updated forum successfully"`
}

type DeleteForumResponse struct {
	Success bool   `json:"success"`
	Message string `json:"Deleted forum successfully"`
}

type ForumPost struct {
	ID        int32    `json:"id" example:"1"`
	ForumID   int32    `json:"forum_id" example:"5"`
	UserID    int32    `json:"user_id" example:"10"`
	Title     string   `json:"title" example:"How to train effectively?"`
	Content   string   `json:"content" example:"Here are some useful tips..."`
	Images    []string `json:"images" example:"[\"img1.png\", \"img2.jpg\"]"`
	LikeCount int32    `json:"like_count" example:"12"`
	CreatedAt string   `json:"created_at" example:"2025-10-12T09:00:00Z"`
}

type ForumComment struct {
	ID        int32    `json:"id" example:"100"`
	PostID    int32    `json:"post_id" example:"1"`
	UserID    int32    `json:"user_id" example:"15"`
	Content   string   `json:"content" example:"Great advice!"`
	Images    []string `json:"images" example:"[\"comment_img1.png\"]"`
	LikeCount int32    `json:"like_count" example:"3"`
	CreatedAt string   `json:"created_at" example:"2025-10-12T09:10:00Z"`
}

type ForumCommentResponse struct {
	Success bool   `json:"success" example:"true"`
	Message string `json:"message" example:"comment created successfully"`
	Data    struct {
		Comment ForumComment `json:"comment"`
	} `json:"data"`
}

type ForumPostResponse struct {
	Success bool   `json:"success" example:"true"`
	Message string `json:"message" example:"post created successfully"`
	Data    struct {
		Comment ForumPost `json:"post"`
	} `json:"data"`
}

type Image struct {
	ID       int32  `json:"id" example:"1"`
	ImageURL string `json:"image_url" example:"https://picsum.photos/seed/picsum/200/300"`
}
type ImageInRawMessage struct {
	Image Image `json:"RawMessage"`
	Valid bool  `json:"Valid" example:"true"`
}

type ListPostForumResponse struct {
	ID           int32               `json:"id" example:"2"`
	ForumID      int32               `json:"forum_id" example:"1"`
	UserID       int32               `json:"user_id" example:"1"`
	Title        string              `json:"title" example:"First Post in Forum"`
	Content      string              `json:"content" example:"This is my first post in the forum!"`
	LikeCount    int32               `json:"like_count" example:"0"`
	DislikeCount int32               `json:"dislike_count" example:"0"`
	CreatedAt    time.Time           `json:"created_at" example:"2025-10-12T05:17:48.326974Z"`
	UpdatedAt    time.Time           `json:"updated_at" example:"2025-10-12T05:17:48.326974Z"`
	Images       []ImageInRawMessage `json:"images"`
}
