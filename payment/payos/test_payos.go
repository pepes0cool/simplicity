package payos

import (
	"context"
	"fmt"
	"log"

	"github.com/pepes0cool/simplicity/payment"
	"github.com/pepes0cool/simplicity/util"
)

func main() {
	config, err := util.LoadConfig(".")
	if err != nil {
		log.Fatal("cannot load config:", err)
	}

	gateway := NewPayOSGateway(config)

	req := payment.CheckoutRequest{
		PaymentID:  12345,
		Amount:     50000,
		OrderInfo:  "Test Payment",
		BuyerName:  "Test User",
		BuyerEmail: "test@example.com",
		BuyerPhone: "0123456789",
	}

	result, err := gateway.CreatePaymentURL(context.Background(), req)
	if err != nil {
		fmt.Printf("ERROR: %s\n", err)
	} else {
		fmt.Printf("SUCCESS: %s\n", result.PaymentURL)
	}
}
