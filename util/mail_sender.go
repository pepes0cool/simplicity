package util

import (
	"fmt"
	"gopkg.in/gomail.v2"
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
