package db

import (
	"Simplicity/util"
	"context"
	"database/sql"
	"github.com/stretchr/testify/require"
	"testing"
)

func TestCreateUser(t *testing.T) {
	CreateUser(t)
}

func CreateUser(t *testing.T) (User, error) {
}
