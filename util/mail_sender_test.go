package util

import (
	"testing"

	"github.com/stretchr/testify/require"
)

func TestNewSmtpSender(t *testing.T) {
	sender := NewSmtpSender("Test", "from@test.com", "user", "pass", "smtp.test.com", 587)
	require.NotNil(t, sender)
	
	smtpSender, ok := sender.(*SmtpSender)
	require.True(t, ok)
	require.Equal(t, "Test", smtpSender.name)
	require.Equal(t, "from@test.com", smtpSender.fromEmailAddress)
}

func TestNewResendEmailSender(t *testing.T) {
	sender := NewResendEmailSender("api_key", "from@test.com", "Test")
	require.NotNil(t, sender)

	resendSender, ok := sender.(*ResendEmailSender)
	require.True(t, ok)
	require.Equal(t, "Test", resendSender.name)
	require.Equal(t, "from@test.com", resendSender.fromEmail)
	require.NotNil(t, resendSender.client)
}

func TestMockEmailSender_SendEmail(t *testing.T) {
	called := false
	mock := &MockEmailSender{
		SendEmailFn: func(subject string, content string, to []string, cc []string, bcc []string, attachFiles []string) error {
			called = true
			require.Equal(t, "Hello", subject)
			return nil
		},
	}

	err := mock.SendEmail("Hello", "World", []string{"to@test.com"}, nil, nil, nil)
	require.NoError(t, err)
	require.True(t, called)
}

func TestSmtpSender_SendEmail(t *testing.T) {
	// We use an invalid port to ensure it doesn't actually try to connect to a real server during tests
	// but we verify that it fails as expected when trying to dial.
	sender := NewSmtpSender("Test", "from@test.com", "user", "pass", "localhost", 1)
	err := sender.SendEmail("Sub", "Cont", []string{"to@test.com"}, nil, nil, nil)
	require.Error(t, err)
}
