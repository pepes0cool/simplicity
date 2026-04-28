package api

import (
	"context"
	"fmt"
	"log"
	"time"
)

func (server *Server) startCronJobs() {
	go func() {
		// Run every hour
		ticker := time.NewTicker(1 * time.Hour)
		defer ticker.Stop()
		for {
			<-ticker.C
			server.cleanPendingUploads()
		}
	}()
}

func (server *Server) cleanPendingUploads() {
	ctx := context.Background()
	
	// 1. Clean Bosses
	bossUuids, err := server.store.ListPendingBosses(ctx)
	if err == nil && len(bossUuids) > 0 {
		for _, u := range bossUuids {
			// Delete all files with this boss UUID prefix
			prefix := fmt.Sprintf("static/bosses/%s/", u.String())
			_ = server.Cloud.S3Storage.DeleteByPrefix(ctx, prefix)
		}
		err = server.store.DeletePendingBosses(ctx)
		if err != nil {
			log.Printf("Failed to delete pending bosses from db: %v", err)
		} else {
			log.Printf("Cleaned %d orphaned pending bosses", len(bossUuids))
		}
	}

	// 2. Clean Soundtracks
	soundtrackUuids, err := server.store.ListPendingSoundtracks(ctx)
	if err == nil && len(soundtrackUuids) > 0 {
		for _, u := range soundtrackUuids {
			// Delete all files with this soundtrack UUID prefix
			prefix := fmt.Sprintf("static/soundtracks/%s/", u.String())
			_ = server.Cloud.S3Storage.DeleteByPrefix(ctx, prefix)
		}
		err = server.store.DeletePendingSoundtracks(ctx)
		if err != nil {
			log.Printf("Failed to delete pending soundtracks from db: %v", err)
		} else {
			log.Printf("Cleaned %d orphaned pending soundtracks", len(soundtrackUuids))
		}
	}
	// 3. Clean Heroes
	heroUuids, err := server.store.ListPendingHeroes(ctx)
	if err == nil && len(heroUuids) > 0 {
		for _, u := range heroUuids {
			// Delete all files with this hero UUID prefix
			prefix := fmt.Sprintf("static/heroes/%s/", u.String())
			_ = server.Cloud.S3Storage.DeleteByPrefix(ctx, prefix)
		}
		err = server.store.DeletePendingHeroes(ctx)
		if err != nil {
			log.Printf("Failed to delete pending heroes from db: %v", err)
		} else {
			log.Printf("Cleaned %d orphaned pending heroes", len(heroUuids))
		}
	}
}
