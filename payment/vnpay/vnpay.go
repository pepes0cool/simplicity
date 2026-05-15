package vnpay

import (
	"context"
	"crypto/hmac"
	"crypto/sha512"
	"encoding/hex"
	"fmt"
	"net/url"
	"sort"
	"strconv"
	"strings"
	"time"

	"github.com/pepes0cool/simplicity/payment"
	"github.com/pepes0cool/simplicity/util"
)

type Gateway struct {
	config util.Config
}

func NewVNPayGateway(config util.Config) *Gateway {
	return &Gateway{
		config: config,
	}
}

func (g *Gateway) CreatePaymentURL(ctx context.Context, paymentID int32, amount float64, orderInfo string, ipAddr string) (*payment.CheckoutResult, error) {
	if g.config.VNPayTmnCode == "" || g.config.VNPayHashSecret == "" || g.config.VNPayUrl == "" {
		return nil, fmt.Errorf("VNPay configuration is missing")
	}

	vnpParams := make(map[string]string)
	vnpParams["vnp_Version"] = "2.1.0"
	vnpParams["vnp_Command"] = "pay"
	vnpParams["vnp_TmnCode"] = g.config.VNPayTmnCode
	vnpParams["vnp_Amount"] = strconv.FormatInt(int64(amount*100), 10)
	vnpParams["vnp_CurrCode"] = "VND"
	vnpParams["vnp_TxnRef"] = strconv.Itoa(int(paymentID))
	vnpParams["vnp_OrderInfo"] = orderInfo
	vnpParams["vnp_OrderType"] = "other"
	vnpParams["vnp_Locale"] = "en"
	// Sanitize IP Address (VNPAY doesn't like IPv6 loopback ::1)
	if ipAddr == "::1" || ipAddr == "" {
		ipAddr = "127.0.0.1"
	}

	vnpParams["vnp_IpAddr"] = ipAddr
	vnpParams["vnp_ReturnUrl"] = g.config.VNPayReturnUrl

	loc, err := time.LoadLocation("Asia/Ho_Chi_Minh")
	if err != nil {
		loc = time.Local
	}
	now := time.Now().In(loc)
	vnpParams["vnp_CreateDate"] = now.Format("20060102150405")
	vnpParams["vnp_ExpireDate"] = now.Add(15 * time.Minute).Format("20060102150405")

	// Sort keys
	var keys []string
	for k := range vnpParams {
		keys = append(keys, k)
	}
	sort.Strings(keys)

	// Build query string
	var queryParts []string
	for _, k := range keys {
		val := vnpParams[k]
		if val != "" {
			encodedVal := url.QueryEscape(val)
			encodedKey := url.QueryEscape(k)
			queryParts = append(queryParts, fmt.Sprintf("%s=%s", encodedKey, encodedVal))
		}
	}

	queryString := strings.Join(queryParts, "&")

	// Generate hash
	h := hmac.New(sha512.New, []byte(g.config.VNPayHashSecret))
	h.Write([]byte(queryString))
	secureHash := hex.EncodeToString(h.Sum(nil))

	paymentURL := fmt.Sprintf("%s?%s&vnp_SecureHash=%s", g.config.VNPayUrl, queryString, secureHash)

	return &payment.CheckoutResult{
		PaymentURL: paymentURL,
	}, nil
}

func (g *Gateway) ProcessIPN(queryString map[string]string) (*payment.IPNResult, error) {
	vnpSecureHash := queryString["vnp_SecureHash"]
	if vnpSecureHash == "" {
		return nil, fmt.Errorf("missing vnp_SecureHash")
	}

	// Filter out secure hash params
	vnpParams := make(map[string]string)
	for k, v := range queryString {
		if k != "vnp_SecureHash" && k != "vnp_SecureHashType" {
			vnpParams[k] = v
		}
	}

	var keys []string
	for k := range vnpParams {
		keys = append(keys, k)
	}
	sort.Strings(keys)

	var hashDataParts []string
	for _, k := range keys {
		val := vnpParams[k]
		if val != "" {
			encodedKey := url.QueryEscape(k)
			encodedVal := url.QueryEscape(val)
			hashDataParts = append(hashDataParts, fmt.Sprintf("%s=%s", encodedKey, encodedVal))
		}
	}

	hashDataString := strings.Join(hashDataParts, "&")
	h := hmac.New(sha512.New, []byte(g.config.VNPayHashSecret))
	h.Write([]byte(hashDataString))
	expectedHash := hex.EncodeToString(h.Sum(nil))

	if !strings.EqualFold(expectedHash, vnpSecureHash) {
		return &payment.IPNResult{
			IsSuccess:    false,
			ResponseCode: "97", // Invalid signature
		}, nil
	}

	paymentIDStr := vnpParams["vnp_TxnRef"]
	paymentID, err := strconv.ParseInt(paymentIDStr, 10, 32)
	if err != nil {
		return nil, fmt.Errorf("invalid vnp_TxnRef: %s", paymentIDStr)
	}

	responseCode := vnpParams["vnp_ResponseCode"]
	isSuccess := responseCode == "00" && vnpParams["vnp_TransactionStatus"] == "00"

	return &payment.IPNResult{
		PaymentID:            int32(paymentID),
		GatewayTransactionID: vnpParams["vnp_TransactionNo"],
		IsSuccess:            isSuccess,
		ResponseCode:         responseCode,
	}, nil
}
