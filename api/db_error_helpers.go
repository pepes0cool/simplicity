package api

import (
	"errors"

	"github.com/lib/pq"
)

func isUniqueViolation(err error) bool {
	if err == nil {
		return false
	}
	var pgErr *pq.Error
	if !errors.As(err, &pgErr) {
		return false
	}
	return string(pgErr.Code) == "23505"
}
