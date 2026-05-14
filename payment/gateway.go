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

type Gateway interface {
	CreatePaymentURL(ctx context.Context, paymentID int32, amount float64, orderInfo string, ipAddr string) (*CheckoutResult, error)
	ProcessIPN(queryString map[string]string) (*IPNResult, error)
}
