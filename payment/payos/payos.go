package payos

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"strconv"
	"time"

	payos "github.com/payOSHQ/payos-lib-golang"
	"github.com/pepes0cool/simplicity/payment"
	"github.com/pepes0cool/simplicity/util"
)

type Gateway struct {
	config util.Config
}

func maskKey(key string) string {
	if key == "" {
		return "<empty>"
	}
	if len(key) <= 8 {
		return "***"
	}
	return key[:4] + "..." + key[len(key)-4:]
}

func NewPayOSGateway(config util.Config) *Gateway {
	fmt.Printf("[PayOS DEBUG] NewPayOSGateway initialization\n")
	fmt.Printf("[PayOS DEBUG] Keys check: ClientID=%s, APIKey=%s, ChecksumKey=%s\n",
		maskKey(config.PayOSClientID),
		maskKey(config.PayOSAPIKey),
		maskKey(config.PayOSChecksumKey),
	)

	if config.PayOSClientID != "" && config.PayOSAPIKey != "" && config.PayOSChecksumKey != "" {
		fmt.Printf("[PayOS DEBUG] Registering keys with payos.Key...\n")
		payos.Key(config.PayOSClientID, config.PayOSAPIKey, config.PayOSChecksumKey)
		if config.PayOSWebhookURL != "" {
			fmt.Printf("[PayOS DEBUG] Webhook URL set to: %s. Starting auto-confirm...\n", config.PayOSWebhookURL)
			go func() {
				// Wait for server to start
				time.Sleep(2 * time.Second)
				_, err := payos.ConfirmWebhook(config.PayOSWebhookURL)
				if err != nil {
					fmt.Printf("[PayOS DEBUG] Failed to confirm PayOS webhook URL: %v\n", err)
				} else {
					fmt.Printf("[PayOS DEBUG] Successfully confirmed PayOS webhook URL: %s\n", config.PayOSWebhookURL)
				}
			}()
		} else {
			fmt.Printf("[PayOS DEBUG] PayOSWebhookURL is empty, skipping auto-confirm\n")
		}
	} else {
		fmt.Printf("[PayOS DEBUG] Warning: Initialization skipped because one or more config keys are missing!\n")
	}

	return &Gateway{
		config: config,
	}
}

func (g *Gateway) CreatePaymentURL(ctx context.Context, req payment.CheckoutRequest) (*payment.CheckoutResult, error) {
	fmt.Printf("[PayOS DEBUG] CreatePaymentURL invoked\n")
	fmt.Printf("[PayOS DEBUG] Config Check: ClientID=%s, APIKey=%s, ChecksumKey=%s\n",
		maskKey(g.config.PayOSClientID),
		maskKey(g.config.PayOSAPIKey),
		maskKey(g.config.PayOSChecksumKey),
	)

	if g.config.PayOSClientID == "" || g.config.PayOSAPIKey == "" || g.config.PayOSChecksumKey == "" {
		err := fmt.Errorf("PayOS configuration is missing")
		fmt.Printf("[PayOS DEBUG] Error: %v\n", err)
		return nil, err
	}

	amount := int(req.Amount)
	orderCode := int64(req.PaymentID)
	
	fmt.Printf("[PayOS DEBUG] Request Data: OrderCode=%d, Amount=%d, Description=%q, ReturnUrl=%q, CancelUrl=%q\n",
		orderCode, amount, req.OrderInfo, g.config.PayOSReturnURL, g.config.PayOSCancelURL)
	fmt.Printf("[PayOS DEBUG] Buyer Data: Name=%q, Email=%q, Phone=%q, Address=%q\n",
		req.BuyerName, req.BuyerEmail, req.BuyerPhone, req.BuyerAddress)

	signature := g.GenerateSignature(amount, g.config.PayOSCancelURL, req.OrderInfo, orderCode, g.config.PayOSReturnURL)
	fmt.Printf("[PayOS DEBUG] Generated Signature: %s\n", signature)

	body := payos.CheckoutRequestType{
		OrderCode:    orderCode,
		Amount:       amount,
		Description:  req.OrderInfo,
		ReturnUrl:    g.config.PayOSReturnURL,
		CancelUrl:    g.config.PayOSCancelURL,
		Signature:    &signature,
		BuyerName:    &req.BuyerName,
		BuyerEmail:   &req.BuyerEmail,
		BuyerPhone:   &req.BuyerPhone,
		BuyerAddress: &req.BuyerAddress,
	}

	fmt.Printf("[PayOS DEBUG] Calling payos.CreatePaymentLink...\n")
	data, err := payos.CreatePaymentLink(body)
	if err != nil {
		fmt.Printf("[PayOS DEBUG] payos.CreatePaymentLink failed: %v\n", err)
		
		fmt.Printf("[PayOS DEBUG] Attempting fallback GetPaymentLinkInformation for OrderCode=%d...\n", orderCode)
		existingData, getErr := payos.GetPaymentLinkInformation(strconv.FormatInt(orderCode, 10))
		if getErr == nil {
			checkoutUrl := fmt.Sprintf("https://pay.payos.vn/web/%s", existingData.Id)
			fmt.Printf("[PayOS DEBUG] Fallback success! Reusing existing checkout URL: %s\n", checkoutUrl)
			return &payment.CheckoutResult{
				PaymentURL: checkoutUrl,
			}, nil
		}
		fmt.Printf("[PayOS DEBUG] Fallback GetPaymentLinkInformation also failed: %v\n", getErr)
		return nil, fmt.Errorf("failed to create PayOS payment link: %w", err)
	}

	fmt.Printf("[PayOS DEBUG] payos.CreatePaymentLink succeeded. CheckoutURL: %s\n", data.CheckoutUrl)
	return &payment.CheckoutResult{
		PaymentURL: data.CheckoutUrl,
	}, nil
}

func (g *Gateway) GenerateSignature(amount int, cancelUrl, description string, orderCode int64, returnUrl string) string {
	// amount=$amount&cancelUrl=$cancelUrl&description=$description&orderCode=$orderCode&returnUrl=$returnUrl
	data := fmt.Sprintf("amount=%d&cancelUrl=%s&description=%s&orderCode=%d&returnUrl=%s",
		amount, cancelUrl, description, orderCode, returnUrl)

	fmt.Printf("[PayOS DEBUG] Signature Raw String: %s\n", data)

	h := hmac.New(sha256.New, []byte(g.config.PayOSChecksumKey))
	h.Write([]byte(data))
	sig := hex.EncodeToString(h.Sum(nil))
	
	return sig
}

func (g *Gateway) VerifyWebhook(webhookBody payos.WebhookType) (*payos.WebhookDataType, error) {
	data, err := payos.VerifyPaymentWebhookData(webhookBody)
	if err != nil {
		return nil, err
	}
	return data, nil
}
