import logging
import smtplib
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
from typing import Optional
from app.core.config import settings

logger = logging.getLogger(__name__)


class EmailService:
    """Production-grade email service supporting direct SMTP (e.g., Gmail, Resend, SendGrid)."""

    @staticmethod
    def is_smtp_configured() -> bool:
        """Check if SMTP credentials are provided in the environment."""
        return bool(settings.SMTP_HOST and settings.SMTP_USER and settings.SMTP_PASSWORD)

    @classmethod
    def send_password_reset_email(cls, to_email: str, reset_link: str) -> bool:
        """
        Send a formatted password reset email to the recipient via configured SMTP.
        Returns True on success, False on error.
        """
        if not cls.is_smtp_configured():
            logger.warning("SMTP not configured; cannot send email via EmailService.")
            return False

        from_email = settings.SMTP_FROM_EMAIL or settings.SMTP_USER
        from_header = f'"{settings.SMTP_FROM_NAME}" <{from_email}>'

        msg = MIMEMultipart("alternative")
        msg["Subject"] = "Reset Your RecallAI Password"
        msg["From"] = from_header
        msg["To"] = to_email

        # Plain-text version
        plain_text = (
            f"Hello,\n\n"
            f"We received a request to reset your password for your RecallAI account ({to_email}).\n\n"
            f"Click the link below to set a new password:\n"
            f"{reset_link}\n\n"
            f"If you did not request a password reset, you can safely ignore this email.\n"
        )

        # Responsive HTML version
        html_content = f"""
        <!DOCTYPE html>
        <html>
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1.0">
          <title>Reset Your Password</title>
        </head>
        <body style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #F4F7EE; margin: 0; padding: 32px 16px;">
          <table align="center" border="0" cellpadding="0" cellspacing="0" width="100%" style="max-width: 520px; background-color: #ffffff; border-radius: 16px; border: 1px solid #E1E8D5; box-shadow: 0 4px 12px rgba(0,0,0,0.05); overflow: hidden;">
            <tr>
              <td style="padding: 32px 32px 20px; text-align: center;">
                <div style="display: inline-block; width: 56px; height: 56px; background: linear-gradient(135deg, #638737 0%, #456123 100%); border-radius: 12px; line-height: 56px; text-align: center;">
                  <span style="font-size: 28px; color: #ffffff;">&#128274;</span>
                </div>
                <h2 style="color: #213311; margin: 16px 0 8px; font-size: 24px; font-weight: 700;">Reset Your Password</h2>
                <p style="color: #556644; font-size: 15px; margin: 0; line-height: 1.5;">
                  We received a request to reset the password for your RecallAI account (<strong>{to_email}</strong>).
                </p>
              </td>
            </tr>
            <tr>
              <td style="padding: 10px 32px 24px; text-align: center;">
                <a href="{reset_link}" target="_blank" style="display: inline-block; background-color: #50732A; color: #ffffff; text-decoration: none; font-weight: 600; font-size: 16px; padding: 14px 32px; border-radius: 10px; box-shadow: 0 2px 6px rgba(80, 115, 42, 0.3);">
                  Reset My Password
                </a>
              </td>
            </tr>
            <tr>
              <td style="padding: 0 32px 32px; color: #778866; font-size: 13px; line-height: 1.5;">
                <p style="margin: 0 0 8px;">If the button above does not work, copy and paste this link into your browser:</p>
                <p style="margin: 0; word-break: break-all;">
                  <a href="{reset_link}" style="color: #50732A; text-decoration: underline;">{reset_link}</a>
                </p>
                <hr style="border: none; border-top: 1px solid #EDF2E4; margin: 24px 0 16px;" />
                <p style="margin: 0; font-size: 12px; color: #889977;">
                  If you did not request this password reset, please disregard this email. Your password will remain unchanged.
                </p>
              </td>
            </tr>
          </table>
        </body>
        </html>
        """

        msg.attach(MIMEText(plain_text, "plain"))
        msg.attach(MIMEText(html_content, "html"))

        try:
            port = settings.SMTP_PORT or 587
            if port == 465:
                # SSL
                with smtplib.SMTP_SSL(settings.SMTP_HOST, port, timeout=10.0) as server:
                    server.login(settings.SMTP_USER, settings.SMTP_PASSWORD)
                    server.send_message(msg)
            else:
                # STARTTLS (default for Gmail, SendGrid, Resend)
                with smtplib.SMTP(settings.SMTP_HOST, port, timeout=10.0) as server:
                    if settings.SMTP_TLS:
                        server.starttls()
                    server.login(settings.SMTP_USER, settings.SMTP_PASSWORD)
                    server.send_message(msg)

            logger.info(f"Successfully dispatched password reset email to {to_email}")
            return True
        except Exception as exc:
            logger.error(f"Failed to send email via SMTP to {to_email}: {exc}")
            return False


email_service = EmailService()
