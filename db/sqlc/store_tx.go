package db

import (
	"context"
	"fmt"
)

type RedeemStoreItemTxParams struct {
	UserID          int32  `json:"user_id"`
	StoreItemID     int32  `json:"store_item_id"`
	ShippingAddress string `json:"shipping_address"`
	FullName        string `json:"full_name"`
	PhoneNumber     string `json:"phone_number"`
}

type RedeemStoreItemTxResult struct {
	Redemption UserRedemption `json:"redemption"`
	NewStock   int32          `json:"new_stock"`
}

// RedeemStoreItemTx performs store item redemption:
// 1. Fetches item to get price
// 2. Decreases stock
// 3. Subtracts user challenge points
// 4. Creates redemption record
// All in a single transaction.
func (store *SQLStore) RedeemStoreItemTx(ctx context.Context, arg RedeemStoreItemTxParams) (RedeemStoreItemTxResult, error) {
	var result RedeemStoreItemTxResult

	err := store.ExecTx(ctx, func(q Querier) error {
		// 1. Get item details
		item, err := q.GetStoreItem(ctx, arg.StoreItemID)
		if err != nil {
			return err
		}

		if !item.IsActive {
			return fmt.Errorf("item is not active")
		}

		// 2. Decrease stock
		newStock, err := q.DecreaseStoreItemStock(ctx, arg.StoreItemID)
		if err != nil {
			return err
		}
		result.NewStock = newStock

		// 3. Subtract points
		_, err = q.SubtractUserChallengePoints(ctx, SubtractUserChallengePointsParams{
			UserID: arg.UserID,
			Amount: item.PricePoints,
		})
		if err != nil {
			return err
		}

		// 4. Create redemption record
		redemption, err := q.CreateUserRedemption(ctx, CreateUserRedemptionParams{
			UserID:          arg.UserID,
			StoreItemID:     arg.StoreItemID,
			Status:          "PENDING",
			ShippingAddress: arg.ShippingAddress,
			FullName:        arg.FullName,
			PhoneNumber:     arg.PhoneNumber,
		})
		if err != nil {
			return err
		}

		result.Redemption = redemption
		return nil
	})

	return result, err
}
