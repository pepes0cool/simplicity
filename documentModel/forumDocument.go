package documentModel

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
