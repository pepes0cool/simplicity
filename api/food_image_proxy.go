package api

import (
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
)

var remoteImageProxyClient = &http.Client{Timeout: 15 * time.Second}

func (server *Server) ProxyFoodImage(ctx *gin.Context) {
	server.proxyRemoteImage(ctx, []string{"/static/food/"})
}

func (server *Server) ProxyExerciseImage(ctx *gin.Context) {
	server.proxyRemoteImage(ctx, []string{"/static/exercises/"})
}

func (server *Server) proxyRemoteImage(ctx *gin.Context, allowedPaths []string) {
	rawSource := strings.TrimSpace(ctx.Query("source"))
	if rawSource == "" {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "source is required"})
		return
	}

	sourceURL, err := url.Parse(rawSource)
	if err != nil || sourceURL.Scheme == "" || sourceURL.Host == "" {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "invalid source"})
		return
	}

	host := strings.ToLower(sourceURL.Hostname())
	if host != "simplicityfitness.site" && host != "www.simplicityfitness.site" {
		ctx.JSON(http.StatusForbidden, gin.H{"error": "source host is not allowed"})
		return
	}

	pathAllowed := false
	for _, allowedPath := range allowedPaths {
		if strings.HasPrefix(sourceURL.Path, allowedPath) {
			pathAllowed = true
			break
		}
	}
	if !pathAllowed {
		ctx.JSON(http.StatusForbidden, gin.H{"error": "source path is not allowed"})
		return
	}

	req, err := http.NewRequestWithContext(ctx.Request.Context(), http.MethodGet, sourceURL.String(), nil)
	if err != nil {
		ctx.JSON(http.StatusBadGateway, gin.H{"error": "failed to prepare upstream request"})
		return
	}

	resp, err := remoteImageProxyClient.Do(req)
	if err != nil {
		ctx.JSON(http.StatusBadGateway, gin.H{"error": "failed to fetch upstream image"})
		return
	}
	defer resp.Body.Close()

	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		ctx.JSON(http.StatusBadGateway, gin.H{"error": "upstream image request failed"})
		return
	}

	contentType := resp.Header.Get("Content-Type")
	if contentType == "" {
		contentType = "image/jpeg"
	}

	ctx.Header("Content-Type", contentType)
	ctx.Header("Cache-Control", "public, max-age=604800, stale-while-revalidate=86400")
	if contentLength := resp.Header.Get("Content-Length"); contentLength != "" {
		ctx.Header("Content-Length", contentLength)
	}

	ctx.Status(http.StatusOK)
	_, _ = io.Copy(ctx.Writer, resp.Body)
}
