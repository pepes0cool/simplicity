package util

import (
	"bytes"
	"fmt"
	"image"
	"image/color/palette"
	"image/draw"
	"image/gif"
	"image/jpeg"
	"os"
)

func CreateExerciseGIF(imagePaths []string) ([]byte, error) {
	var frames []*image.Paletted
	var delays []int

	for _, path := range imagePaths {
		fmt.Println(path)
		file, err := os.Open(path)
		if err != nil {
			continue
		}
		img, err := jpeg.Decode(file)
		file.Close()
		if err != nil {
			continue
		}

		// Convert to paletted image (GIF frame)
		paletted := image.NewPaletted(img.Bounds(), palette.Plan9)
		draw.Draw(paletted, img.Bounds(), img, image.Point{}, draw.Src)

		frames = append(frames, paletted)
		delays = append(delays, 30)
	}

	if len(frames) == 0 {
		return nil, nil
	}

	buf := new(bytes.Buffer)
	err := gif.EncodeAll(buf, &gif.GIF{
		Image: frames,
		Delay: delays,
	})
	if err != nil {
		fmt.Println(err.Error())
		return nil, err
	}

	return buf.Bytes(), nil
}
