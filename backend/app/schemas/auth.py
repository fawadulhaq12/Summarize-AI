import re
from typing import Optional
from pydantic import BaseModel, Field, field_validator
from app.schemas.profile import ProfileResponse

NAME_REGEX = re.compile(r"^[a-zA-Z\s'-]{2,50}$")
EMAIL_REGEX = re.compile(r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$")
PASSWORD_LETTER_REGEX = re.compile(r"[A-Za-z]")
PASSWORD_DIGIT_REGEX = re.compile(r"[0-9]")


class SignUpRequest(BaseModel):
    full_name: str
    email: str
    password: str

    @field_validator("full_name")
    @classmethod
    def validate_full_name(cls, v: str) -> str:
        trimmed = v.strip()
        if not NAME_REGEX.match(trimmed):
            raise ValueError(
                "Please enter a valid full name (at least 2 letters, no numbers or special symbols)."
            )
        return trimmed

    @field_validator("email")
    @classmethod
    def validate_email(cls, v: str) -> str:
        trimmed = v.strip().lower()
        if not EMAIL_REGEX.match(trimmed):
            raise ValueError(
                "Please enter a valid email address in proper format (e.g., name@example.com)."
            )
        return trimmed

    @field_validator("password")
    @classmethod
    def validate_password(cls, v: str) -> str:
        if v != v.strip() or len(v) < 8 or not PASSWORD_LETTER_REGEX.search(v) or not PASSWORD_DIGIT_REGEX.search(v):
            raise ValueError(
                "Password must be at least 8 characters long and include both letters and numbers."
            )
        return v


class LoginRequest(BaseModel):
    email: str
    password: str

    @field_validator("email")
    @classmethod
    def validate_email(cls, v: str) -> str:
        trimmed = v.strip().lower()
        if not EMAIL_REGEX.match(trimmed):
            raise ValueError(
                "Please enter a valid email address in proper format (e.g., name@example.com)."
            )
        return trimmed

    @field_validator("password")
    @classmethod
    def validate_password(cls, v: str) -> str:
        if len(v) < 6:
            raise ValueError("Please enter your password (minimum 6 characters).")
        return v


class ForgotPasswordRequest(BaseModel):
    email: str
    redirect_to: Optional[str] = None

    @field_validator("email")
    @classmethod
    def validate_email(cls, v: str) -> str:
        trimmed = v.strip().lower()
        if not EMAIL_REGEX.match(trimmed):
            raise ValueError(
                "Please enter a valid email address in proper format (e.g., name@example.com)."
            )
        return trimmed


class ChangePasswordRequest(BaseModel):
    current_password: str = Field(..., min_length=1)
    new_password: str = Field(..., min_length=6, max_length=128)


class ResetPasswordRequest(BaseModel):
    new_password: str = Field(..., min_length=6, max_length=128)

    @field_validator("new_password")
    @classmethod
    def validate_new_password(cls, v: str) -> str:
        if v != v.strip() or len(v) < 8 or not PASSWORD_LETTER_REGEX.search(v) or not PASSWORD_DIGIT_REGEX.search(v):
            raise ValueError(
                "Password must be at least 8 characters long and include both letters and numbers."
            )
        return v


class AuthResponse(BaseModel):
    access_token: str
    refresh_token: Optional[str] = None
    token_type: str = "bearer"
    user: ProfileResponse


class MessageResponse(BaseModel):
    message: str
