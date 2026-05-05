package api

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/google/uuid"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestServer_AdminInitializeStoreItem(t *testing.T) {
	adminUser := db.User{ID: 1, Role: db.UserRoleADMIN}
	
	store := &mockAdminStore{
		initializeStoreItemFn: func(ctx context.Context, argUuid uuid.UUID) (db.StoreItem, error) {
			return db.StoreItem{Uuid: argUuid, Name: "PENDING"}, nil
		},
	}

	router, token := newAdminTestRouter(t, store, &adminUser)

	req, _ := http.NewRequest(http.MethodPost, "/api/admin/store/init", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusCreated, w.Code)
}

func TestServer_AdminCreateStoreItem(t *testing.T) {
	adminUser := db.User{ID: 1, Role: db.UserRoleADMIN}
	itemUuid := uuid.New()

	reqBody := AdminFinalizeStoreItemRequest{
		Uuid:        itemUuid.String(),
		Name:        "Test Item",
		Description: "Test Description",
		PricePoints: 100,
		Stock:       10,
		IsActive:    true,
	}

	store := &mockAdminStore{
		finalizeStoreItemFn: func(ctx context.Context, arg db.FinalizeStoreItemParams) (db.StoreItem, error) {
			require.Equal(t, itemUuid, arg.Uuid)
			require.Equal(t, reqBody.Name, arg.Name)
			return db.StoreItem{Uuid: arg.Uuid, Name: arg.Name}, nil
		},
	}

	router, token := newAdminTestRouter(t, store, &adminUser)
	body, _ := json.Marshal(reqBody)

	req, _ := http.NewRequest(http.MethodPost, "/api/admin/store", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_AdminUpdateStoreItem(t *testing.T) {
	adminUser := db.User{ID: 1, Role: db.UserRoleADMIN}
	itemUuid := uuid.New()
	newName := "Updated Name"

	reqBody := AdminUpdateStoreItemRequest{
		Name: &newName,
	}

	store := &mockAdminStore{
		updateStoreItemFn: func(ctx context.Context, arg db.UpdateStoreItemParams) (db.StoreItem, error) {
			require.Equal(t, itemUuid, arg.Uuid)
			require.Equal(t, newName, arg.Name.String)
			return db.StoreItem{Uuid: arg.Uuid, Name: arg.Name.String}, nil
		},
	}

	router, token := newAdminTestRouter(t, store, &adminUser)
	body, _ := json.Marshal(reqBody)

	req, _ := http.NewRequest(http.MethodPut, fmt.Sprintf("/api/admin/store/%s", itemUuid.String()), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_AdminDeleteStoreItem(t *testing.T) {
	adminUser := db.User{ID: 1, Role: db.UserRoleADMIN}
	itemUuid := uuid.New()

	store := &mockAdminStore{
		deleteStoreItemFn: func(ctx context.Context, argUuid uuid.UUID) error {
			require.Equal(t, itemUuid, argUuid)
			return nil
		},
	}

	router, token := newAdminTestRouter(t, store, &adminUser)

	req, _ := http.NewRequest(http.MethodDelete, fmt.Sprintf("/api/admin/store/%s", itemUuid.String()), nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_AdminInitStoreItemUpload(t *testing.T) {
	adminUser := db.User{ID: 1, Role: db.UserRoleADMIN}
	itemUuid := uuid.New()

	store := &mockAdminStore{}
	router, token := newAdminTestRouter(t, store, &adminUser)

	req, _ := http.NewRequest(http.MethodPost, fmt.Sprintf("/api/admin/store/%s/upload", itemUuid.String()), nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
	
	var resp ResponseAPI
	err := json.Unmarshal(w.Body.Bytes(), &resp)
	require.NoError(t, err)
	require.True(t, resp.Success)
	data := resp.Data
	require.NotEmpty(t, data["upload_url"])
}

func TestServer_ListStoreItems(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}

	store := &mockAdminStore{
		listStoreItemsFn: func(ctx context.Context, arg db.ListStoreItemsParams) ([]db.StoreItem, error) {
			return []db.StoreItem{{ID: 1, Name: "Item 1"}}, nil
		},
	}

	router, token := newAdminTestRouter(t, store, &user)

	req, _ := http.NewRequest(http.MethodGet, "/api/store", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_RedeemStoreItem(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}

	reqBody := RedeemStoreItemRequest{
		StoreItemId:     1,
		ShippingAddress: "123 Test St",
		FullName:        "Test User",
		PhoneNumber:     "1234567890",
	}

	store := &mockAdminStore{
		redeemStoreItemTxFn: func(ctx context.Context, arg db.RedeemStoreItemTxParams) (db.RedeemStoreItemTxResult, error) {
			require.Equal(t, user.ID, arg.UserID)
			require.Equal(t, reqBody.StoreItemId, arg.StoreItemID)
			return db.RedeemStoreItemTxResult{
				Redemption: db.UserRedemption{ID: 1, UserID: arg.UserID, StoreItemID: arg.StoreItemID},
				NewStock:   9,
			}, nil
		},
	}

	router, token := newAdminTestRouter(t, store, &user)
	body, _ := json.Marshal(reqBody)

	req, _ := http.NewRequest(http.MethodPost, "/api/store/redeem", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}
