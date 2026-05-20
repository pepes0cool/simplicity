package api

import "fmt"

func (server *Server) sendPasswordResetOTPEmail(firstName, email, otp string) error {
	subject := "Reset your Simplicity password"
	content := fmt.Sprintf(`
	<!DOCTYPE html>
	<html>
	<body style="margin:0; padding:0; background-color:#f4f4f4;">
	    <table width="100%%" cellpadding="0" cellspacing="0" style="background-color:#f4f4f4; padding:20px;">
	        <tr>
	            <td align="center">
	                <table width="100%%" cellpadding="0" cellspacing="0"
	                       style="max-width:480px; background-color:#ffffff;
	                              border-radius:8px; padding:24px;
	                              font-family: Arial, sans-serif;">
	                    <tr>
	                        <td align="center" style="padding-bottom:16px;">
	                            <h2 style="margin:0; color:#d32f2f;">
	                                Password Reset
	                            </h2>
	                        </td>
	                    </tr>
	                    <tr>
	                        <td style="color:#333333; font-size:14px;">
	                            <p style="margin:0 0 12px 0;">
	                                Hello <strong>%s</strong>,
	                            </p>
	                            <p style="margin:0 0 16px 0;">
	                                Use this verification code to reset your Simplicity password:
	                            </p>
	                        </td>
	                    </tr>
	                    <tr>
	                        <td align="center" style="padding:20px 0;">
	                            <div style="
	                                display:inline-block;
	                                padding:12px 24px;
	                                font-size:28px;
	                                letter-spacing:6px;
	                                color:#ffffff;
	                                background-color:#d32f2f;
	                                border-radius:6px;
	                                font-weight:bold;">
	                                %s
	                            </div>
	                        </td>
	                    </tr>
	                    <tr>
	                        <td style="color:#555555; font-size:13px;">
	                            <p style="margin:0 0 8px 0;">
	                                ⏰ This code will expire in <strong>10 minutes</strong>.
	                            </p>
	                            <p style="margin:0;">
	                                If you did not request a password reset, you can safely ignore this email.
	                            </p>
	                        </td>
	                    </tr>
	                    <tr>
	                        <td style="padding-top:20px; font-size:12px; color:#999999; text-align:center;">
	                            © 2026 Simplicity. All rights reserved.
	                        </td>
	                    </tr>
	                </table>
	            </td>
	        </tr>
	    </table>
	</body>
	</html>
	`, firstName, otp)

	return server.util.mailer.SendEmail(subject, content, []string{email}, nil, nil, nil)
}

func (server *Server) sendSignupOTPEmail(firstName, email, otp string) error {
	subject := "Welcome to Simplicity - Verify your email"
	content := fmt.Sprintf(`
<!DOCTYPE html>
<html>
<body style="margin:0; padding:0; background-color:#f4f4f4;">
    <table width="100%%" cellpadding="0" cellspacing="0" style="background-color:#f4f4f4; padding:20px;">
        <tr>
            <td align="center">
                <table width="100%%" cellpadding="0" cellspacing="0"
                       style="max-width:480px; background-color:#ffffff;
                              border-radius:8px; padding:24px;
                              font-family: Arial, sans-serif;">

                    <tr>
                        <td align="center" style="padding-bottom:16px;">
                            <h2 style="margin:0; color:#d32f2f;">
                                Email Verification
                            </h2>
                        </td>
                    </tr>

                    <tr>
                        <td style="color:#333333; font-size:14px;">
                            <p style="margin:0 0 12px 0;">
                                Hello <strong>%s</strong>,
                            </p>
                            <p style="margin:0 0 16px 0;">
                                Use the following verification code to complete your registration:
                            </p>
                        </td>
                    </tr>

                    <tr>
                        <td align="center" style="padding:20px 0;">
                            <div style="
                                display:inline-block;
                                padding:12px 24px;
                                font-size:28px;
                                letter-spacing:6px;
                                color:#ffffff;
                                background-color:#d32f2f;
                                border-radius:6px;
                                font-weight:bold;">
                                %s
                            </div>
                        </td>
                    </tr>

                    <tr>
                        <td style="color:#555555; font-size:13px;">
                            <p style="margin:0 0 8px 0;">
                                ⏰ This code will expire in <strong>10 minutes</strong>.
                            </p>
                            <p style="margin:0;">
                                If you did not request this email, you can safely ignore it.
                            </p>
                        </td>
                    </tr>

                    <tr>
                        <td style="padding-top:20px; font-size:12px; color:#999999; text-align:center;">
                            © 2026 Simplicity. All rights reserved.
                        </td>
                    </tr>

                </table>
            </td>
        </tr>
    </table>
</body>
</html>
`, firstName, otp)

	return server.util.mailer.SendEmail(subject, content, []string{email}, nil, nil, nil)
}
