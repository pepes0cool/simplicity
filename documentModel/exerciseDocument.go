package documentModel

type ListExerciseResponse struct {
	ID        string            `json:"id" example:"1"`
	Name      string            `json:"name" example:"Push Ups"`
	Force     string            `json:"force" example:"push"`
	Level     string            `json:"level" example:"beginner"`
	Mechanic  string            `json:"mechanic" example:"compound"`
	Equipment string            `json:"equipment" example:"body only"`
	Category  string            `json:"category" example:"strength"`
	CreatedAt string            `json:"created_at" example:"2025-10-12T09:00:00Z"`
	UpdatedAt string            `json:"updated_at" example:"2025-10-12T09:00:00Z"`
	ImageUrl  ImageInRawMessage `json:"image_url"`
}
