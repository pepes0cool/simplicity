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

func NewPayOSGateway(config util.Config) *Gateway {
	if config.PayOSClientID != "" && config.PayOSAPIKey != "" && config.PayOSChecksumKey != "" {
		payos.Key(config.PayOSClientID, config.PayOSAPIKey, config.PayOSChecksumKey)
		if config.PayOSWebhookURL != "" {
			go func() {
				// Wait for server to start
				time.Sleep(2 * time.Second)
				_, err := payos.ConfirmWebhook(config.PayOSWebhookURL)
				if err != nil {
					fmt.Printf("Failed to confirm PayOS webhook URL: %v\n", err)
				} else {
					fmt.Printf("Successfully confirmed PayOS webhook URL: %s\n", config.PayOSWebhookURL)
				}
			}()
		}
	}

	return &Gateway{
		config: config,
	}
}

func (g *Gateway) CreatePaymentURL(ctx context.Context, req payment.CheckoutRequest) (*payment.CheckoutResult, error) {
	if g.config.PayOSClientID == "" || g.config.PayOSAPIKey == "" || g.config.PayOSChecksumKey == "" {
		return nil, fmt.Errorf("PayOS configuration is missing")
	}

	amount := int(req.Amount)
	orderCode := int64(req.PaymentID)
	signature := g.GenerateSignature(amount, g.config.PayOSCancelURL, req.OrderInfo, orderCode, g.config.PayOSReturnURL)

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

	data, err := payos.CreatePaymentLink(body)
	if err != nil {
		existingData, getErr := payos.GetPaymentLinkInformation(strconv.FormatInt(orderCode, 10))
		if getErr == nil {
			checkoutUrl := fmt.Sprintf("https://pay.payos.vn/web/%s", existingData.Id)
			return &payment.CheckoutResult{
				PaymentURL: checkoutUrl,
			}, nil
		}
		return nil, fmt.Errorf("failed to create PayOS payment link: %w", err)
	}

	return &payment.CheckoutResult{
		PaymentURL: data.CheckoutUrl,
	}, nil
}

func (g *Gateway) GenerateSignature(amount int, cancelUrl, description string, orderCode int64, returnUrl string) string {
	// amount=$amount&cancelUrl=$cancelUrl&description=$description&orderCode=$orderCode&returnUrl=$returnUrl
	data := fmt.Sprintf("amount=%d&cancelUrl=%s&description=%s&orderCode=%d&returnUrl=%s",
		amount, cancelUrl, description, orderCode, returnUrl)

	h := hmac.New(sha256.New, []byte(g.config.PayOSChecksumKey))
	h.Write([]byte(data))
	return hex.EncodeToString(h.Sum(nil))
}

func (g *Gateway) VerifyWebhook(webhookBody payos.WebhookType) (*payos.WebhookDataType, error) {
	data, err := payos.VerifyPaymentWebhookData(webhookBody)
	if err != nil {
		return nil, err
	}
	return data, nil
}
