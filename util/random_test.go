package util

import (
	"testing"
	"time"

	"github.com/stretchr/testify/require"
)

func TestRandomInt(t *testing.T) {
	min := int64(5)
	max := int64(10)
	for i := 0; i < 100; i++ {
		got := RandomInt(min, max)
		require.GreaterOrEqual(t, got, min)
		require.LessOrEqual(t, got, max)
	}
}

func TestRandomString(t *testing.T) {
	n := 10
	got := RandomString(n)
	require.Equal(t, n, len(got))
}

func TestRandomOTP(t *testing.T) {
	got := RandomOTP()
	require.Equal(t, 6, len(got))
	for _, c := range got {
		require.Contains(t, digits, string(c))
	}
}

func TestRandomName(t *testing.T) {
	got := RandomName()
	require.Equal(t, 6, len(got))
}

func TestRandomEmail(t *testing.T) {
	got := RandomEmail()
	require.Contains(t, got, "@gmail.com")
	require.Greater(t, len(got), 10)
}

func TestRandomDate(t *testing.T) {
	got := RandomDate()
	require.WithinDuration(t, time.Now(), got, time.Second)
}

func TestRandomFloat(t *testing.T) {
	for i := 0; i < 100; i++ {
		got := RandomFloat()
		require.GreaterOrEqual(t, got, float32(0))
		require.LessOrEqual(t, got, float32(1000))
	}
}
