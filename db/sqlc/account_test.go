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
	fullName := sql.NullString{String: util.RandomName(), Valid: true}
	username := sql.NullString{String: util.RandomName(), Valid: true}
	password, _ := util.HashPassword("123456")
	hashedPassword := sql.NullString{String: password, Valid: true}
	args := CreateUserParams{
		FullName:     fullName,
		Username:     username,
		Email:        util.RandomEmail(),
		PasswordHash: hashedPassword,
	}
	account, err := testQueries.CreateUser(context.Background(), args)
	require.NoError(t, err)
	require.NotEmpty(t, account)

	require.Equal(t, username, account.Username)
	require.Equal(t, hashedPassword, account.PasswordHash)
	require.Equal(t, args.FullName, account.FullName)
	require.Equal(t, args.Email, account.Email)
	return account, nil
}
