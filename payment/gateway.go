package payment

import "context"

type CheckoutResult struct {
	PaymentURL string
}

type IPNResult struct {
	PaymentID            int32
	GatewayTransactionID string
	IsSuccess            bool
	ResponseCode         string
}

type CheckoutRequest struct {
	PaymentID    int32
	Amount       float64
	OrderInfo    string
	IPAddr       string
	BuyerName    string
	BuyerEmail   string
	BuyerPhone   string
	BuyerAddress string
}

type Gateway interface {
	CreatePaymentURL(ctx context.Context, req CheckoutRequest) (*CheckoutResult, error)
}
