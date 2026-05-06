package api

import (
	"database/sql"
	"encoding/json"
	"fmt"
	"math"
	"net/http"
	"strconv"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type HeroResponse struct {
	ID          int32     `json:"id"`
	Uuid        string    `json:"uuid"`
	Status      string    `json:"status"`
	Name        string    `json:"name"`
	BaseHp      int32     `json:"base_hp"`
	BaseDmg     int32     `json:"base_dmg"`
	HpGrowth    int32     `json:"hp_growth"`
	DmgGrowth   int32     `json:"dmg_growth"`
	CurrentHp   int32     `json:"current_hp,omitempty"`
	CurrentDmg  int32     `json:"current_dmg,omitempty"`
	Level       int32     `json:"level"`
	IdleUrl     string    `json:"idle_url"`
	AttackUrl   string    `json:"attack_url"`
	HurtUrl     string    `json:"hurt_url"`
	DeathUrl    string    `json:"death_url"`
	IsExclusive bool      `json:"is_exclusive"`
	UnlockCoins int32     `json:"unlock_coins"`
	UpgradeCost int32     `json:"upgrade_cost"`
	CreatedAt   time.Time `json:"created_at"`
}

func calculateUpgradeCost(level int32) int32 {
	return int32(math.Floor(100 * math.Pow(float64(level), 1.6)))
}

func newHeroResponse(hero db.Hero) HeroResponse {
	resp := HeroResponse{
		ID:          hero.ID,
		Uuid:        hero.Uuid.String(),
		Status:      hero.Status,
		BaseHp:      hero.BaseHp.Int32,
		BaseDmg:     hero.BaseDmg.Int32,
		HpGrowth:    hero.HpGrowth,
		DmgGrowth:   hero.DmgGrowth,
		Level:       1, // Templates are base level 1
		IsExclusive: hero.IsExclusive,
		UnlockCoins: hero.UnlockCoins,
		UpgradeCost: calculateUpgradeCost(1), // Base level 1 template cost
		CreatedAt:   hero.CreatedAt,
	}
	if hero.Name.Valid {
		resp.Name = hero.Name.String
	}
	if hero.IdleUrl.Valid {
		resp.IdleUrl = hero.IdleUrl.String
	}
	if hero.AttackUrl.Valid {
		resp.AttackUrl = hero.AttackUrl.String
	}
	if hero.HurtUrl.Valid {
		resp.HurtUrl = hero.HurtUrl.String
	}
	if hero.DeathUrl.Valid {
		resp.DeathUrl = hero.DeathUrl.String
	}
	return resp
}

func newUserHeroResponse(row db.ListUserHeroesRow) HeroResponse {
	resp := HeroResponse{
		ID:          row.HeroID,
		Status:      "ACTIVE",
		BaseHp:      row.BaseHp.Int32,
		BaseDmg:     row.BaseDmg.Int32,
		HpGrowth:    row.HpGrowth,
		DmgGrowth:   row.DmgGrowth,
		CurrentHp:   row.CurrentHp,
		CurrentDmg:  row.CurrentDmg,
		Level:       row.Level,
		IsExclusive: false,
		UnlockCoins: row.UnlockCoins,
		UpgradeCost: calculateUpgradeCost(row.Level),
		CreatedAt:   row.CreatedAt,
	}
	if row.HeroName.Valid {
		resp.Name = row.HeroName.String
	}
	if row.IdleUrl.Valid {
		resp.IdleUrl = row.IdleUrl.String
	}
	if row.AttackUrl.Valid {
		resp.AttackUrl = row.AttackUrl.String
	}
	if row.HurtUrl.Valid {
		resp.HurtUrl = row.HurtUrl.String
	}
	if row.DeathUrl.Valid {
		resp.DeathUrl = row.DeathUrl.String
	}
	return resp
}

// AdminInitHeroUpload godoc
// @Summary      Initialize a hero upload (Admin only)
// @Description  Generates a UUID and pre-signed upload URLs for hero animations and model. Creates a PENDING hero record.
// @Tags         Admin
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Success      200   {object}  ResponseAPI "Initialization successful"
// @Failure      500   {object}  ResponseAPI "Internal Server Error"
// @Router       /api/admin/heroes/setup [post]
func (server *Server) AdminInitHeroUpload(ctx *gin.Context) {
	heroUuid := uuid.New()

	_, err := server.store.InitializeHero(ctx, heroUuid)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	animations := []string{"idle", "attack", "hurt", "death"}
	uploads := make(map[string]string)
	publicUrls := make(map[string]string)

	for _, anim := range animations {
		objectKey := fmt.Sprintf("static/heroes/%s/%s/%s.gif", heroUuid.String(), anim, anim)
		uploadUrl, publicUrl, err := server.Cloud.S3Storage.GeneratePresignedURL(ctx, objectKey, "image/gif", 15*time.Minute)
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(fmt.Errorf("failed to generate presigned URL for %s: %w", anim, err)))
			return
		}
		uploads[anim] = uploadUrl
		publicUrls[anim] = publicUrl
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Hero initialization successful",
		Data: map[string]interface{}{
			"uuid":        heroUuid.String(),
			"upload_urls": uploads,
			"public_urls": publicUrls,
		},
	})
}

type AdminFinalizeHeroRequest struct {
	Uuid        string `json:"uuid" binding:"required,uuid"`
	Name        string `json:"name" binding:"required"`
	BaseHp      int32  `json:"base_hp" binding:"required,min=1"`
	BaseDmg     int32  `json:"base_dmg" binding:"required,min=1"`
	HpGrowth    int32  `json:"hp_growth" binding:"required,min=0"`
	DmgGrowth   int32  `json:"dmg_growth" binding:"required,min=0"`
	IdleUrl     string `json:"idle_url" binding:"required,url"`
	AttackUrl   string `json:"attack_url" binding:"required,url"`
	HurtUrl     string `json:"hurt_url" binding:"required,url"`
	DeathUrl    string `json:"death_url" binding:"required,url"`
	UnlockCoins int32  `json:"unlock_coins" binding:"required,gte=0"`
	IsExclusive bool   `json:"is_exclusive"`
}

// AdminFinalizeHero godoc
// @Summary      Finalize a new hero template (Admin only)
// @Description  Allows administrators to finalize a hero creation with all metadata.
// @Tags         Admin
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        hero  body      AdminFinalizeHeroRequest   true  "Hero details"
// @Success      200   {object}  ResponseAPI "Hero finalized successfully"
// @Failure      400   {object}  ResponseAPI "Bad Request"
// @Failure      500   {object}  ResponseAPI "Internal Server Error"
// @Router       /api/admin/heroes [post]
func (server *Server) AdminFinalizeHero(ctx *gin.Context) {
	var req AdminFinalizeHeroRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	heroUuid, err := uuid.Parse(req.Uuid)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	hero, err := server.store.FinalizeHero(ctx, db.FinalizeHeroParams{
		Uuid:        heroUuid,
		Name:        sql.NullString{String: req.Name, Valid: true},
		BaseHp:      sql.NullInt32{Int32: req.BaseHp, Valid: true},
		BaseDmg:     sql.NullInt32{Int32: req.BaseDmg, Valid: true},
		HpGrowth:    req.HpGrowth,
		DmgGrowth:   req.DmgGrowth,
		IdleUrl:     sql.NullString{String: req.IdleUrl, Valid: true},
		AttackUrl:   sql.NullString{String: req.AttackUrl, Valid: true},
		HurtUrl:     sql.NullString{String: req.HurtUrl, Valid: true},
		DeathUrl:    sql.NullString{String: req.DeathUrl, Valid: true},
		UnlockCoins: req.UnlockCoins,
		IsExclusive: req.IsExclusive,
	})
	if err != nil {
		ctx.JSON(http.StatusNotModified, errorResponse(fmt.Errorf("hero initialization not found or already finalized")))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Hero finalized successfully",
		Data: map[string]interface{}{
			"hero": newHeroResponse(hero),
		},
	})
}

func (server *Server) ListHeroes(ctx *gin.Context) {
	page, pageSize, ok := parsePageAndSize(ctx, 1, 20, 100)
	if !ok {
		return
	}

	heroes, err := server.store.ListHeroes(ctx, db.ListHeroesParams{
		Limit:  int32(pageSize),
		Offset: int32((page - 1) * pageSize),
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	totalHeroes, err := server.store.CountHeroes(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	totalPages := int(totalHeroes) / int(pageSize)
	if int(totalHeroes)%int(pageSize) != 0 {
		totalPages++
	}

	var response []HeroResponse
	for _, h := range heroes {
		response = append(response, newHeroResponse(h))
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"heroes":      response,
			"total_count": totalHeroes,
			"total_pages": totalPages,
			"page_id":     page,
			"page_size":   pageSize,
		},
	})
}

type HeroSkillEffect struct {
	Type  string  `json:"type" binding:"required,oneof=multiplier shield heal"`
	Value float64 `json:"value" binding:"required"`
	Stat  string  `json:"stat"`
}

func (e *HeroSkillEffect) Validate() error {
	switch e.Type {
	case "multiplier":
		if e.Stat == "" {
			return fmt.Errorf("stat is required for 'multiplier' type (e.g., 'damage', 'hp')")
		}
		// Define allowed stats for multipliers
		allowed := map[string]bool{"damage": true, "hp": true}
		if !allowed[e.Stat] {
			return fmt.Errorf("invalid stat for multiplier: %s. Allowed: damage, hp", e.Stat)
		}
	case "heal", "shield":
		if e.Stat == "" {
			e.Stat = "hp" // Auto-default to hp
		}
		if e.Stat != "hp" {
			return fmt.Errorf("type '%s' can only target 'hp'", e.Type)
		}
	}
	return nil
}

type AdminCreateHeroSkillRequest struct {
	HeroId      int32           `json:"hero_id" binding:"required,min=1"`
	Name        string          `json:"name" binding:"required"`
	Description string          `json:"description"`
	SkillEffect HeroSkillEffect `json:"skill_effect" binding:"required"`
	Duration    int32           `json:"duration" binding:"min=0"`
	Cooldown    int32           `json:"cooldown" binding:"min=0"`
	UnlockCoins int32           `json:"unlock_coins" binding:"required,min=0"`
}

func (server *Server) AdminCreateHeroSkill(ctx *gin.Context) {
	var req AdminCreateHeroSkillRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	if err := req.SkillEffect.Validate(); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	updatedPayload, err := json.Marshal(req.SkillEffect)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	skill, err := server.store.CreateHeroSkill(ctx, db.CreateHeroSkillParams{
		HeroID:        req.HeroId,
		Name:          req.Name,
		Description:   sql.NullString{String: req.Description, Valid: req.Description != ""},
		EffectPayload: updatedPayload,
		Duration:      req.Duration,
		Cooldown:      req.Cooldown,
		UnlockCoins:   req.UnlockCoins,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"skill": skill,
		},
	})
}

func (server *Server) ListUserHeroes(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	userHeroes, err := server.store.ListUserHeroes(ctx, payload.User.ID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	var response []HeroResponse
	for _, uh := range userHeroes {
		response = append(response, newUserHeroResponse(uh))
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"user_heroes": response,
		},
	})
}

// GetHeroDetail godoc
// @Summary      Get hero template details with skills
// @Description  Returns metadata and skills for a specific hero template.
// @Tags         Heroes
// @Produce      json
// @Param        id   path      int  true  "Hero ID"
// @Success      200  {object}  ResponseAPI
// @Router       /api/heroes/{id} [get]
func (server *Server) GetHeroDetail(ctx *gin.Context) {
	heroIdStr := ctx.Param("id")
	heroId, err := strconv.ParseInt(heroIdStr, 10, 32)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(fmt.Errorf("invalid hero id")))
		return
	}

	hero, err := server.store.GetHero(ctx, int32(heroId))
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, errorResponse(fmt.Errorf("hero not found")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	skills, err := server.store.ListHeroSkills(ctx, int32(heroId))
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"hero":   newHeroResponse(hero),
			"skills": skills,
		},
	})
}

// GetUserHeroDetail godoc
// @Summary      Get user's hero instance details with skills
// @Description  Returns user-specific hero stats, level, and template skills.
// @Tags         Heroes
// @Produce      json
// @Security     BearerAuth
// @Param        id   path      int  true  "Hero ID"
// @Success      200  {object}  ResponseAPI
// @Router       /api/user/heroes/{id} [get]
func (server *Server) GetUserHeroDetail(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	heroIdStr := ctx.Param("id")
	heroId, err := strconv.ParseInt(heroIdStr, 10, 32)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(fmt.Errorf("invalid hero id")))
		return
	}

	// Fetch user hero instance
	userHero, err := server.store.GetUserHero(ctx, db.GetUserHeroParams{
		UserID: payload.User.ID,
		HeroID: int32(heroId),
	})
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, errorResponse(fmt.Errorf("user hero not found")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	// Fetch hero template
	hero, err := server.store.GetHero(ctx, int32(heroId))
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	// Fetch skills
	skills, err := server.store.ListHeroSkills(ctx, int32(heroId))
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	// Combine into a response that includes current stats
	resp := newUserHeroResponse(db.ListUserHeroesRow{
		ID:          userHero.ID,
		HeroID:      userHero.HeroID,
		Level:       userHero.Level,
		IsUnlocked:  userHero.IsUnlocked,
		CreatedAt:   userHero.CreatedAt,
		HeroName:    hero.Name,
		BaseHp:      hero.BaseHp,
		BaseDmg:     hero.BaseDmg,
		HpGrowth:    hero.HpGrowth,
		DmgGrowth:   hero.DmgGrowth,
		IdleUrl:     hero.IdleUrl,
		AttackUrl:   hero.AttackUrl,
		HurtUrl:     hero.HurtUrl,
		DeathUrl:    hero.DeathUrl,
		UnlockCoins: hero.UnlockCoins,
		// Calculate current stats
		CurrentHp:  hero.BaseHp.Int32 + (userHero.Level-1)*hero.HpGrowth,
		CurrentDmg: hero.BaseDmg.Int32 + (userHero.Level-1)*hero.DmgGrowth,
	})
	resp.UpgradeCost = calculateUpgradeCost(userHero.Level)

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"user_hero": resp,
			"skills":    skills,
		},
	})
}

type UpgradeUserHeroRequest struct {
	HeroId int32 `json:"hero_id" binding:"required,min=1"`
}

func (server *Server) UpgradeUserHero(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	var req UpgradeUserHeroRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	// Check if the hero exists and is unlocked in user's collection
	userHero, err := server.store.GetUserHero(ctx, db.GetUserHeroParams{
		UserID: payload.User.ID,
		HeroID: req.HeroId,
	})
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, errorResponse(fmt.Errorf("hero not found in your collection")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if !userHero.IsUnlocked {
		ctx.JSON(http.StatusForbidden, errorResponse(fmt.Errorf("hero is locked, please unlock it first")))
		return
	}

	// Calculate dynamic upgrade cost
	upgradeCost := calculateUpgradeCost(userHero.Level)

	_, err = server.store.SubtractUserCoins(ctx, db.SubtractUserCoinsParams{
		Amount: upgradeCost,
		UserID: payload.User.ID,
	})
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusForbidden, gin.H{"error": "Not enough coins"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	userHero, err = server.store.UpgradeUserHero(ctx, db.UpgradeUserHeroParams{
		UserID: payload.User.ID,
		HeroID: req.HeroId,
	})
	if err != nil {
		// Rollback coins visually (simplified)
		_, _ = server.store.AddUserCoins(ctx, db.AddUserCoinsParams{
			Amount: upgradeCost,
			UserID: payload.User.ID,
		})
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Hero upgraded successfully",
		Data: map[string]interface{}{
			"user_hero": userHero,
		},
	})
}

type UnlockUserHeroRequest struct {
	HeroId int32 `json:"hero_id" binding:"required,min=1"`
}

func (server *Server) UnlockUserHero(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	var req UnlockUserHeroRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	// 1. Get hero template to find the dynamic unlock cost
	hero, err := server.store.GetHero(ctx, req.HeroId)
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, errorResponse(fmt.Errorf("hero not found")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	unlockCost := hero.UnlockCoins

	_, err = server.store.SubtractUserCoins(ctx, db.SubtractUserCoinsParams{
		Amount: unlockCost,
		UserID: payload.User.ID,
	})
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusForbidden, gin.H{"error": "Not enough coins"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	userHero, err := server.store.CreateUserHero(ctx, db.CreateUserHeroParams{
		UserID:     payload.User.ID,
		HeroID:     req.HeroId,
		Level:      1,
		IsUnlocked: true,
	})
	if err != nil {
		_, _ = server.store.AddUserCoins(ctx, db.AddUserCoinsParams{
			Amount: unlockCost,
			UserID: payload.User.ID,
		})
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "Hero unlocked successfully",
		Data: map[string]interface{}{
			"user_hero": userHero,
		},
	})
}
