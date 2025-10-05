package validator

import (
	"github.com/go-playground/validator/v10"
	"regexp"
)

var emailRegexp = regexp.MustCompile(`^[a-zA-Z0-9._-]+@[a-zA-Z0-9._-]+\.[a-zA-Z]{2,}$`)

func ValidateEmail(fl validator.FieldLevel) bool {
	return emailRegexp.MatchString(fl.Field().String())
}
