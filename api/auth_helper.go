package api

import (
	"context"
	"fmt"
	"time"
)

const (
	refreshTokenKeyPrefix = "current_refresh:"
)

func (server *Server) getCurrentRefreshKey(userID int32) string {
	return fmt.Sprintf("%s%d", refreshTokenKeyPrefix, userID)
}

func (server *Server) storeCurrentRefreshToken(ctx context.Context, userID int32, refreshToken string) error {
	key := server.getCurrentRefreshKey(userID)
	return server.redisOp.redis.Set(ctx, key, refreshToken, server.util.config.RefreshTokenDuration+5*time.Minute).Err()
}
func (server *Server) getStoredRefreshToken(ctx context.Context, userID int32) (string, error) {
	key := server.getCurrentRefreshKey(userID)
	return server.redisOp.redis.Get(ctx, key).Result()
}
func (server *Server) deleteCurrentRefreshToken(ctx context.Context, userID int32) error {
	key := server.getCurrentRefreshKey(userID)
	return server.redisOp.redis.Del(ctx, key).Err()
}
