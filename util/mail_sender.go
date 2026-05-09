package util

import (
	"errors"
	"fmt"
	"github.com/resend/resend-go/v2"
	"gopkg.in/gomail.v2"
	"strings"
)

type EmailSender interface {
	SendEmail(subject string, content string, to []string, cc []string, bcc []string, attachFiles []string) error
}
type SmtpSender struct {
	name              string
	fromEmailAddress  string
	fromEmailUsername string
	fromEmailPassword string
	smtpHost          string
	smtpPort          int
}

func NewSmtpSender(name string, fromEmailAddress string, fromEmailUsername string, fromEmailPassword string, smtpHost string, smtpPort int) EmailSender {
	return &SmtpSender{
		name:              name,
		fromEmailAddress:  fromEmailAddress,
		fromEmailUsername: fromEmailUsername,
		fromEmailPassword: fromEmailPassword,
		smtpHost:          smtpHost,
		smtpPort:          smtpPort,
	}
}
func (sender *SmtpSender) SendEmail(subject string, content string, to []string, cc []string, bcc []string, attachFiles []string) error {
	m := gomail.NewMessage()

	m.SetHeader("From", fmt.Sprintf("%s <%s>", sender.name, sender.fromEmailAddress))
	m.SetHeader("To", to...)
	if len(cc) > 0 {
		m.SetHeader("Cc", cc...)
	}
	if len(bcc) > 0 {
		m.SetHeader("Bcc", bcc...)
	}

	m.SetHeader("Subject", subject)
	m.SetBody("text/html", content)

	for _, f := range attachFiles {
		m.Attach(f)
	}

	d := gomail.NewDialer(sender.smtpHost, sender.smtpPort, sender.fromEmailUsername, sender.fromEmailPassword)
	return d.DialAndSend(m)
}

type ResendEmailSender struct {
	client    *resend.Client
	fromEmail string
	name      string
}

func (r ResendEmailSender) SendEmail(subject string, content string, to []string, cc []string, bcc []string, attachFiles []string) error {
	param := &resend.SendEmailRequest{
		From:    r.name + " <" + r.fromEmail + ">",
		To:      to,
		Cc:      cc,
		Bcc:     bcc,
		Subject: subject,
		Html:    content,
	}
	_, err := r.client.Emails.Send(param)
	if err != nil {
		return err
	}
	return nil
}

func NewResendEmailSender(apiKey string, fromEmail string, name string) EmailSender {
	client := resend.NewClient(apiKey)
	return &ResendEmailSender{
		client:    client,
		fromEmail: fromEmail,
		name:      name,
	}
}

func NewEmailSender(config Config) (EmailSender, error) {
	if strings.TrimSpace(config.ResendAPIKey) != "" {
		if strings.TrimSpace(config.ResendFromEmail) == "" || strings.TrimSpace(config.ResendName) == "" {
			return nil, errors.New("resend email sender requires RESEND_FROM_EMAIL and RESEND_NAME")
		}
		return NewResendEmailSender(config.ResendAPIKey, config.ResendFromEmail, config.ResendName), nil
	}

	if (strings.TrimSpace(config.SmtpHost) != "" && config.SmtpHost != "mock") ||
		config.SmtpPort != 0 ||
		strings.TrimSpace(config.SmtpUsername) != "" ||
		strings.TrimSpace(config.SmtpPassword) != "" ||
		strings.TrimSpace(config.SmtpSenderName) != "" {
		if strings.TrimSpace(config.SmtpHost) == "" ||
			config.SmtpPort == 0 ||
			strings.TrimSpace(config.SmtpUsername) == "" ||
			strings.TrimSpace(config.SmtpPassword) == "" ||
			strings.TrimSpace(config.SmtpSenderName) == "" {
			return nil, errors.New("smtp email sender requires SMTP_HOST, SMTP_PORT, SMTP_USERNAME, SMTP_PASSWORD, and EMAIL_SENDER_NAME")
		}
		return NewSmtpSender(
			config.SmtpSenderName,
			config.SmtpUsername,
			config.SmtpUsername,
			config.SmtpPassword,
			config.SmtpHost,
			config.SmtpPort,
		), nil
	}

	if config.SmtpHost == "mock" {
		return &MockEmailSender{
			SendEmailFn: func(subject string, content string, to []string, cc []string, bcc []string, attachFiles []string) error {
				return nil
			},
		}, nil
	}

	return nil, errors.New("email sender is not configured")
}

type EmailPayload struct {
	To      []string
	Subject string
	Content string
}

type MockEmailSender struct {
	SendEmailFn func(subject string, content string, to []string, cc []string, bcc []string, attachFiles []string) error
}

func (m *MockEmailSender) SendEmail(subject string, content string, to []string, cc []string, bcc []string, attachFiles []string) error {
	return m.SendEmailFn(subject, content, to, cc, bcc, attachFiles)
}
