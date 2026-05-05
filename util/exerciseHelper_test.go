package util

import (
	"image"
	"image/color"
	"image/jpeg"
	"os"
	"path/filepath"
	"testing"

	"github.com/stretchr/testify/require"
)

func TestCreateExerciseGIF(t *testing.T) {
	tmpDir, err := os.MkdirTemp("", "exercise_test")
	require.NoError(t, err)
	defer os.RemoveAll(tmpDir)

	// Create dummy JPEG files
	img1 := image.NewRGBA(image.Rect(0, 0, 10, 10))
	for x := 0; x < 10; x++ {
		for y := 0; y < 10; y++ {
			img1.Set(x, y, color.RGBA{255, 0, 0, 255})
		}
	}
	path1 := filepath.Join(tmpDir, "img1.jpg")
	f1, _ := os.Create(path1)
	jpeg.Encode(f1, img1, nil)
	f1.Close()

	img2 := image.NewRGBA(image.Rect(0, 0, 10, 10))
	for x := 0; x < 10; x++ {
		for y := 0; y < 10; y++ {
			img2.Set(x, y, color.RGBA{0, 255, 0, 255})
		}
	}
	path2 := filepath.Join(tmpDir, "img2.jpg")
	f2, _ := os.Create(path2)
	jpeg.Encode(f2, img2, nil)
	f2.Close()

	tests := []struct {
		name       string
		imagePaths []string
		wantErr    bool
	}{
		{
			name:       "Success",
			imagePaths: []string{path1, path2},
			wantErr:    false,
		},
		{
			name:       "Empty",
			imagePaths: []string{},
			wantErr:    false,
		},
		{
			name:       "InvalidPath",
			imagePaths: []string{"/invalid/path.jpg"},
			wantErr:    false, // The function skips invalid paths
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := CreateExerciseGIF(tt.imagePaths)
			if (err != nil) != tt.wantErr {
				t.Fatalf("CreateExerciseGIF() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.name == "Success" {
				require.NotEmpty(t, got)
			}
			if tt.name == "Empty" {
				require.Nil(t, got)
			}
		})
	}
}
