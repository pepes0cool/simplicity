package api

import (
	"database/sql"
	"fmt"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

// AdminInitializeStoreItem godoc
// @Summary      Initialize a store item (Admin only)
// @Description  Generates a UUID and creates a PENDING store item record.
// @Tags         Admin
// @Produce      json
// @Security     BearerAuth
// @Success      201   {object}  ResponseAPI
// @Router       /api/admin/store/init [post]
func (server *Server) AdminInitializeStoreItem(ctx *gin.Context) {
	itemUuid := uuid.New()

	item, err := server.store.InitializeStoreItem(ctx, itemUuid)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"store_item": item,
		},
	})
}

type AdminFinalizeStoreItemRequest struct {
	Uuid        string   `json:"uuid" binding:"required,uuid"`
	Name        string   `json:"name" binding:"required"`
	Description string   `json:"description"`
	ImageUrls   []string `json:"image_urls"`
	PricePoints int32    `json:"price_points" binding:"required,min=1"`
	Stock       int32    `json:"stock" binding:"required,min=0"`
	IsActive    bool     `json:"is_active"`
}

func (server *Server) AdminCreateStoreItem(ctx *gin.Context) {
	var req AdminFinalizeStoreItemRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	itemUuid, err := uuid.Parse(req.Uuid)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	item, err := server.store.FinalizeStoreItem(ctx, db.FinalizeStoreItemParams{
		Uuid:        itemUuid,
		Name:        req.Name,
		Description: sql.NullString{String: req.Description, Valid: req.Description != ""},
		ImageUrls:   req.ImageUrls,
		PricePoints: req.PricePoints,
		Stock:       req.Stock,
		IsActive:    req.IsActive,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"store_item": item,
		},
	})
}

type AdminUpdateStoreItemRequest struct {
	Name        *string  `json:"name"`
	Description *string  `json:"description"`
	ImageUrls   []string `json:"image_urls"`
	PricePoints *int32   `json:"price_points" binding:"omitempty,min=1"`
	Stock       *int32   `json:"stock" binding:"omitempty,min=0"`
	IsActive    *bool    `json:"is_active"`
}

func (server *Server) AdminUpdateStoreItem(ctx *gin.Context) {
	uuidStr := ctx.Param("uuid")
	itemUuid, err := uuid.Parse(uuidStr)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(fmt.Errorf("invalid uuid")))
		return
	}

	var req AdminUpdateStoreItemRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	arg := db.UpdateStoreItemParams{
		Uuid: itemUuid,
	}

	if req.Name != nil {
		arg.Name = sql.NullString{String: *req.Name, Valid: true}
	}
	if req.Description != nil {
		arg.Description = sql.NullString{String: *req.Description, Valid: true}
	}
	if req.ImageUrls != nil {
		arg.ImageUrls = req.ImageUrls
	}
	if req.PricePoints != nil {
		arg.PricePoints = sql.NullInt32{Int32: *req.PricePoints, Valid: true}
	}
	if req.Stock != nil {
		arg.Stock = sql.NullInt32{Int32: *req.Stock, Valid: true}
	}
	if req.IsActive != nil {
		arg.IsActive = sql.NullBool{Bool: *req.IsActive, Valid: true}
	}

	item, err := server.store.UpdateStoreItem(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"store_item": item,
		},
	})
}

func (server *Server) AdminDeleteStoreItem(ctx *gin.Context) {
	uuidStr := ctx.Param("uuid")
	itemUuid, err := uuid.Parse(uuidStr)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(fmt.Errorf("invalid uuid")))
		return
	}

	// Fetch item to clean up images
	item, err := server.store.GetStoreItemByUuid(ctx, itemUuid)
	if err == nil {
		for _, imgUrl := range item.ImageUrls {
			if key := extractObjectKey(imgUrl); key != "" {
				_ = server.Cloud.S3Storage.DeleteFile(ctx, key)
			}
		}
	}

	err = server.store.DeleteStoreItem(ctx, itemUuid)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Store item deleted successfully",
	})
}

type AdminStoreItemUploadRequest struct {
	Count int32 `json:"count" binding:"required,min=1,max=10"`
}

func (server *Server) AdminInitStoreItemUpload(ctx *gin.Context) {
	uuidStr := ctx.Param("uuid")
	itemUuid, err := uuid.Parse(uuidStr)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(fmt.Errorf("invalid uuid")))
		return
	}

	// Verify item exists (even if PENDING)
	_, err = server.store.GetStoreItemByUuid(ctx, itemUuid)
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, errorResponse(fmt.Errorf("store item not found")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	// Generate a single upload slot for the "+" button
	timestamp := time.Now().UnixNano()
	objectKey := fmt.Sprintf("static/store/%s/img/%d.png", itemUuid.String(), timestamp)

	uploadUrl, publicUrl, err := server.Cloud.S3Storage.GeneratePresignedURL(ctx, objectKey, "image/png", 15*time.Minute)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(fmt.Errorf("failed to generate presigned URL: %w", err)))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"upload_url": uploadUrl,
			"public_url": publicUrl,
		},
	})
}

func (server *Server) ListStoreItems(ctx *gin.Context) {
	page, pageSize, ok := parsePageAndSize(ctx, 1, 20, 100)
	if !ok {
		return
	}

	items, err := server.store.ListStoreItems(ctx, db.ListStoreItemsParams{
		Limit:  int32(pageSize),
		Offset: int32((page - 1) * pageSize),
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"store_items": items,
		},
	})
}

type RedeemStoreItemRequest struct {
	StoreItemId     int32  `json:"store_item_id" binding:"required,min=1"`
	ShippingAddress string `json:"shipping_address" binding:"required"`
	FullName        string `json:"full_name" binding:"required"`
	PhoneNumber     string `json:"phone_number" binding:"required"`
}

func (server *Server) RedeemStoreItem(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	var req RedeemStoreItemRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	// Perform redemption in a single transaction
	result, err := server.store.RedeemStoreItemTx(ctx, db.RedeemStoreItemTxParams{
		UserID:          payload.User.ID,
		StoreItemID:     req.StoreItemId,
		ShippingAddress: req.ShippingAddress,
		FullName:        req.FullName,
		PhoneNumber:     req.PhoneNumber,
	})
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusForbidden, gin.H{"error": "Item not found, out of stock, or insufficient points"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Item redeemed successfully",
		Data: map[string]interface{}{
			"redemption": result.Redemption,
			"new_stock":  result.NewStock,
		},
	})
}
