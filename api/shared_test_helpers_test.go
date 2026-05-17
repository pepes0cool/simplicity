package api

import "time"

func pointerToFloat64(f float64) *float64 {
	return &f
}

func pointerToTime(t time.Time) *time.Time {
	return &t
}
