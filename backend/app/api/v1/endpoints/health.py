import logging
from datetime import datetime, timezone
from fastapi import APIRouter, Response, status
from pydantic import BaseModel
from app.core.config import settings
from app.core.supabase_client import is_supabase_configured

logger = logging.getLogger(__name__)
router = APIRouter()


class HealthResponse(BaseModel):
    status: str
    app_name: str
    environment: str
    supabase_configured: bool
    timestamp: str


class ReadinessResponse(BaseModel):
    status: str
    app_name: str
    environment: str
    supabase_configured: bool
    timestamp: str
    details: str


@router.get("/health", response_model=HealthResponse, tags=["Health"])
def get_health() -> HealthResponse:
    """
    Liveness probe endpoint confirming the backend service process is alive.
    Never exposes keys, credentials, or internal secrets.
    """
    return HealthResponse(
        status="healthy",
        app_name=settings.APP_NAME,
        environment=settings.canonical_env,
        supabase_configured=is_supabase_configured(),
        timestamp=datetime.now(timezone.utc).isoformat(),
    )


@router.get("/ready", response_model=ReadinessResponse, tags=["Health"])
def get_readiness(response: Response) -> ReadinessResponse:
    """
    Readiness probe endpoint verifying required configuration and service dependencies.
    Returns HTTP 200 when ready, or HTTP 503 Service Unavailable when required
    dependencies or Supabase credentials are missing or unconfigured.
    """
    configured = is_supabase_configured()

    if not configured:
        response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
        return ReadinessResponse(
            status="not_ready",
            app_name=settings.APP_NAME,
            environment=settings.canonical_env,
            supabase_configured=False,
            timestamp=datetime.now(timezone.utc).isoformat(),
            details="Supabase credentials (SUPABASE_URL and SUPABASE_ANON_KEY) are not configured.",
        )

    return ReadinessResponse(
        status="ready",
        app_name=settings.APP_NAME,
        environment=settings.canonical_env,
        supabase_configured=True,
        timestamp=datetime.now(timezone.utc).isoformat(),
        details="All required dependencies and Supabase configuration are ready.",
    )
