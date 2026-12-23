from typing import Optional
from pydantic import BaseModel, EmailStr, Field


class ProfileResponse(BaseModel):
    id: str
    full_name: str
    email: str
    phone: Optional[str] = None
    avatar_url: Optional[str] = None
    profile_type: Optional[str] = "student"
    experience_mode: Optional[str] = "study"
    theme_mode: Optional[str] = "light"
    summary_length: Optional[str] = "medium"
    notifications_enabled: Optional[bool] = True
    created_at: Optional[str] = None


class ProfileUpdateRequest(BaseModel):
    full_name: Optional[str] = Field(None, min_length=1, max_length=100)
    email: Optional[EmailStr] = None
    phone: Optional[str] = Field(None, max_length=30)
    avatar_url: Optional[str] = Field(None, max_length=256)
    profile_type: Optional[str] = Field(None, max_length=50)
    experience_mode: Optional[str] = Field(None, max_length=50)
    theme_mode: Optional[str] = Field(None, max_length=50)
    summary_length: Optional[str] = Field(None, max_length=50)
    notifications_enabled: Optional[bool] = None
