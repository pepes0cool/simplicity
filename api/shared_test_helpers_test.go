package api

import "time"

func pointerToString(s string) *string {
	return &s
}

func pointerToFloat64(f float64) *float64 {
	return &f
}

func pointerToInt32(i int32) *int32 {
	return &i
}

func pointerToTime(t time.Time) *time.Time {
	return &t
}
