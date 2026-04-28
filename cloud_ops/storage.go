package cloud_ops

import (
	"context"
	"time"
)

type CloudStorage interface {
	GeneratePresignedURL(ctx context.Context, filename string, fileType string, expiry time.Duration) (uploadURL string, publicURL string, err error)
	DeleteFile(ctx context.Context, filename string) error
	DeleteByPrefix(ctx context.Context, prefix string) error
}
