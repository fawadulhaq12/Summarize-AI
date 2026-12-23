import json
from pathlib import Path
from typing import List, Optional, Union
from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

_BACKEND_DIR = Path(__file__).resolve().parent.parent.parent
_ENV_FILE = _BACKEND_DIR / ".env"


class Settings(BaseSettings):
    """Application runtime settings loaded from environment or .env file."""

    APP_NAME: str = "Summarize AI API"
    APP_ENV: str = "development"
    ENVIRONMENT: Optional[str] = None
    API_V1_PREFIX: str = "/api/v1"
    API_PREFIX: Optional[str] = None
    STUDY_RECOMMENDATION_USE_GEMINI: bool = False
    STUDY_WEB_PUSH_ENABLED: bool = True
    STUDY_CREATION_DB_PATH: Path = _BACKEND_DIR / ".study_creation.sqlite3"

    # Supabase credentials
    SUPABASE_URL: str = ""
    SUPABASE_ANON_KEY: str = ""
    SUPABASE_SERVICE_ROLE_KEY: str = ""
    SUPABASE_JWKS_URL: Optional[str] = None
    SUPABASE_JWT_SECRET: Optional[str] = None

    # SMTP / Email settings for reliable password reset delivery
    SMTP_HOST: Optional[str] = None
    SMTP_PORT: int = 587
    SMTP_USER: Optional[str] = None
    SMTP_PASSWORD: Optional[str] = None
    SMTP_FROM_EMAIL: Optional[str] = None
    SMTP_FROM_NAME: str = "RecallAI"
    SMTP_TLS: bool = True

    # Gemini AI configuration
    GEMINI_API_KEY: str = ""
    GEMINI_MODEL: str = "gemini-flash-latest"

    # CORS origins list or comma-separated string
    CORS_ORIGINS: Union[List[str], str] = [
        "http://localhost:3000",
        "http://localhost:8080",
        "http://127.0.0.1:8080",
        "http://10.0.2.2:8000",
    ]

    @field_validator("CORS_ORIGINS", mode="before")
    @classmethod
    def assemble_cors_origins(cls, v: Union[str, List[str]]) -> List[str]:
        if isinstance(v, str):
            value = v.strip()
            if value.startswith("["):
                return json.loads(value)
            return [origin.strip() for origin in value.split(",") if origin.strip()]
        return v

    @property
    def allowed_origins(self) -> list[str]:
        origins = list(self.CORS_ORIGINS)
        if self.canonical_env.lower() in {"local", "dev", "development"}:
            origins.extend(["http://localhost:7357", "http://127.0.0.1:7357"])
        return list(dict.fromkeys(origins))

    @property
    def canonical_env(self) -> str:
        return self.ENVIRONMENT or self.APP_ENV or "development"

    @property
    def canonical_api_prefix(self) -> str:
        return self.API_PREFIX or self.API_V1_PREFIX or "/api/v1"

    @property
    def resolved_jwks_url(self) -> Optional[str]:
        if self.SUPABASE_JWKS_URL and self.SUPABASE_JWKS_URL.strip():
            return self.SUPABASE_JWKS_URL.strip()
        url = (self.SUPABASE_URL or "").strip().rstrip("/")
        if url and "your_supabase" not in url.lower():
            return f"{url}/auth/v1/.well-known/jwks.json"
        return None

    @property
    def resolved_issuer(self) -> Optional[str]:
        url = (self.SUPABASE_URL or "").strip().rstrip("/")
        if url and "your_supabase" not in url.lower():
            return f"{url}/auth/v1"
        return None

    model_config = SettingsConfigDict(
        env_file=str(_ENV_FILE) if _ENV_FILE.exists() else ".env",
        env_file_encoding="utf-8",
        case_sensitive=True,
        extra="ignore",
    )


settings = Settings()
