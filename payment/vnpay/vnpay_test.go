package vnpay

import (
	"context"
	"crypto/hmac"
	"crypto/sha512"
	"encoding/hex"
	"net/url"
	"strings"
	"testing"

	"github.com/pepes0cool/simplicity/payment"
	"github.com/pepes0cool/simplicity/util"
	"github.com/stretchr/testify/require"
)

func TestCreateCheckoutURL(t *testing.T) {
	config := util.Config{
		VNPayTmnCode:    "DEMO",
		VNPayHashSecret: "SECRET",
		VNPayUrl:        "http://sandbox.vnpayment.vn/paymentv2/vpcpay.html",
		VNPayReturnUrl:  "http://localhost:8080/return",
	}

	gateway := NewVNPayGateway(config)

	result, err := gateway.CreatePaymentURL(context.Background(), payment.CheckoutRequest{
		PaymentID:  123,
		Amount:     100.50,
		OrderInfo:  "Test order",
		IPAddr:     "127.0.0.1",
		BuyerName:  "Test Buyer",
		BuyerEmail: "[EMAIL_ADDRESS]",
	})
	require.NoError(t, err)
	require.NotNil(t, result)

	require.True(t, strings.HasPrefix(result.PaymentURL, config.VNPayUrl))

	parsedURL, err := url.Parse(result.PaymentURL)
	require.NoError(t, err)

	queryParams := parsedURL.Query()
	require.Equal(t, "DEMO", queryParams.Get("vnp_TmnCode"))
	require.Equal(t, "10050", queryParams.Get("vnp_Amount")) // 100.50 * 100
	require.Equal(t, "123", queryParams.Get("vnp_TxnRef"))
	require.Equal(t, "Test order", queryParams.Get("vnp_OrderInfo"))
	require.NotEmpty(t, queryParams.Get("vnp_SecureHash"))
}

func TestProcessIPN(t *testing.T) {
	config := util.Config{
		VNPayHashSecret: "SECRET",
	}
	gateway := NewVNPayGateway(config)

	// Reconstruct valid hash
	// Use same logic as VNPAY hash creation
	params := map[string]string{
		"vnp_Amount":            "10050",
		"vnp_ResponseCode":      "00",
		"vnp_TransactionNo":     "9999",
		"vnp_TransactionStatus": "00",
		"vnp_TxnRef":            "123",
	}

	// Create mock CheckoutURL to just get the hashDataString logic
	// (for test simplicity we just hardcode the expected signature calculation for this specific param set)
	// sorted keys: vnp_Amount, vnp_ResponseCode, vnp_TransactionNo, vnp_TransactionStatus, vnp_TxnRef
	hashDataString := "vnp_Amount=10050&vnp_ResponseCode=00&vnp_TransactionNo=9999&vnp_TransactionStatus=00&vnp_TxnRef=123"

	importCryptoHash := func() string {
		h := gateway.createHmac(hashDataString) // We'll write this helper in test
		return h
	}

	validSig := importCryptoHash()
	params["vnp_SecureHash"] = validSig

	result, err := gateway.ProcessIPN(params)
	require.NoError(t, err)
	require.True(t, result.IsSuccess)
	require.Equal(t, int32(123), result.PaymentID)
	require.Equal(t, "9999", result.GatewayTransactionID)
}

func (g *Gateway) createHmac(data string) string {
	importCrypto := func() string {
		h := hmac.New(sha512.New, []byte(g.config.VNPayHashSecret))
		h.Write([]byte(data))
		return hex.EncodeToString(h.Sum(nil))
	}
	return importCrypto()
}
