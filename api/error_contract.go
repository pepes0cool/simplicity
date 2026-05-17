package api

import (
	"database/sql"
	"encoding/json"
	"errors"
	"strings"
	"unicode"

	"github.com/gin-gonic/gin"
	"github.com/go-playground/validator/v10"
	"github.com/pepes0cool/simplicity/token"
)

var (
	errAuthRequired                = errors.New("auth required")
	errAuthorizationPayloadInvalid = errors.New("authorization payload invalid")
)

type catalogErrorSpec struct {
	Code      string
	Message   string
	Field     string
	Retryable bool
}

type catalogErrorOption func(*catalogErrorSpec)

func withField(field string) catalogErrorOption {
	return func(spec *catalogErrorSpec) {
		spec.Field = field
	}
}

func withRetryable(retryable bool) catalogErrorOption {
	return func(spec *catalogErrorSpec) {
		spec.Retryable = retryable
	}
}

func writeCatalogError(ctx *gin.Context, status int, code, message string, opts ...catalogErrorOption) {
	spec := catalogErrorSpec{
		Code:      code,
		Message:   message,
		Retryable: false,
	}
	for _, opt := range opts {
		opt(&spec)
	}
	ctx.JSON(status, buildCatalogErrorPayload(spec, requestIDFromContext(ctx)))
}

func writeResolvedError(ctx *gin.Context, status int, err error) {
	ctx.JSON(status, buildCatalogErrorPayload(resolveCatalogError(err), requestIDFromContext(ctx)))
}

func errorResponse(err error) gin.H {
	return buildCatalogErrorPayload(resolveCatalogError(err), "")
}

func buildCatalogErrorPayload(spec catalogErrorSpec, requestID string) gin.H {
	payload := gin.H{
		"success":    false,
		"error_code": spec.Code,
		"message":    spec.Message,
		"retryable":  spec.Retryable,
	}
	if spec.Field != "" {
		payload["field"] = spec.Field
	}
	if requestID != "" {
		payload["request_id"] = requestID
	}
	return payload
}

func resolveCatalogError(err error) catalogErrorSpec {
	if err == nil {
		return catalogErrorSpec{
			Code:      "INTERNAL_SERVER_ERROR",
			Message:   "Something went wrong on our side. Please try again later.",
			Retryable: true,
		}
	}

	switch {
	case errors.Is(err, errAuthRequired):
		return catalogErrorSpec{
			Code:    "AUTH_ACCESS_TOKEN_MISSING",
			Message: "You need to sign in to continue.",
		}
	case errors.Is(err, errAuthorizationPayloadInvalid), errors.Is(err, token.ErrInvalidToken):
		return catalogErrorSpec{
			Code:    "AUTH_ACCESS_TOKEN_INVALID",
			Message: "Your session is invalid. Please sign in again.",
		}
	case errors.Is(err, token.ErrExpiredToken):
		return catalogErrorSpec{
			Code:    "AUTH_ACCESS_TOKEN_EXPIRED",
			Message: "Your session has expired. Please sign in again.",
		}
	case errors.Is(err, sql.ErrNoRows):
		return catalogErrorSpec{
			Code:    "RESOURCE_NOT_FOUND",
			Message: "The requested resource was not found.",
		}
	case errors.Is(err, errAlreadySubscribed) || strings.Contains(strings.ToLower(err.Error()), "already have an active subscription"):
		return catalogErrorSpec{
			Code:    "ALREADY_SUBSCRIBED",
			Message: "You already have an active subscription for this plan.",
		}
	case errors.Is(err, errVoucherInactive):
		return catalogErrorSpec{
			Code:    "VOUCHER_INACTIVE",
			Message: "This voucher is currently inactive.",
		}
	case errors.Is(err, errVoucherNotStarted):
		return catalogErrorSpec{
			Code:    "VOUCHER_NOT_ACTIVE",
			Message: "This voucher is not active yet.",
		}
	case errors.Is(err, errVoucherExpired):
		return catalogErrorSpec{
			Code:    "VOUCHER_EXPIRED",
			Message: "This voucher has expired.",
		}
	case errors.Is(err, errVoucherMaxRedemptions):
		return catalogErrorSpec{
			Code:    "VOUCHER_MAX_REDEMPTIONS",
			Message: "This voucher has reached its maximum usage limit.",
		}
	case errors.Is(err, errVoucherPerUserLimitReached):
		return catalogErrorSpec{
			Code:    "VOUCHER_USER_LIMIT_REACHED",
			Message: "You have already redeemed this voucher.",
		}
	case errors.Is(err, errVoucherCheckoutOnly):
		return catalogErrorSpec{
			Code:    "VOUCHER_CHECKOUT_ONLY",
			Message: "This voucher can only be used during subscription checkout.",
		}
	case errors.Is(err, errVoucherWrongType):
		return catalogErrorSpec{
			Code:    "VOUCHER_WRONG_TYPE",
			Message: "This voucher type is not valid for this action.",
		}
	case errors.Is(err, errVoucherPlanMismatch):
		return catalogErrorSpec{
			Code:    "VOUCHER_PLAN_MISMATCH",
			Message: "This voucher does not apply to this subscription plan.",
		}
	}

	var validationErrs validator.ValidationErrors
	if errors.As(err, &validationErrs) && len(validationErrs) > 0 {
		return catalogErrorSpec{
			Code:    "BAD_REQUEST",
			Message: "The request is invalid.",
			Field:   toSnakeCase(validationErrs[0].Field()),
		}
	}

	var syntaxErr *json.SyntaxError
	if errors.As(err, &syntaxErr) {
		return catalogErrorSpec{
			Code:    "BAD_REQUEST",
			Message: "The request is invalid.",
		}
	}

	var typeErr *json.UnmarshalTypeError
	if errors.As(err, &typeErr) {
		return catalogErrorSpec{
			Code:    "BAD_REQUEST",
			Message: "The request is invalid.",
			Field:   typeErr.Field,
		}
	}

	return catalogErrorSpec{
		Code:      "INTERNAL_SERVER_ERROR",
		Message:   "Something went wrong on our side. Please try again later.",
		Retryable: true,
	}
}

func requestIDFromContext(ctx *gin.Context) string {
	return strings.TrimSpace(ctx.GetHeader("X-Request-ID"))
}

func toSnakeCase(value string) string {
	if value == "" {
		return ""
	}

	var out []rune
	for i, r := range value {
		if unicode.IsUpper(r) {
			if i > 0 {
				out = append(out, '_')
			}
			out = append(out, unicode.ToLower(r))
			continue
		}
		out = append(out, unicode.ToLower(r))
	}
	return string(out)
}
