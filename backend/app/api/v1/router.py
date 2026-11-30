from fastapi import APIRouter
from app.api.v1.endpoints import auth, health, profile, summaries

api_router = APIRouter()

# Mount feature endpoints
api_router.include_router(health.router, prefix="", tags=["Health"])
api_router.include_router(auth.router, prefix="/auth", tags=["Authentication"])
api_router.include_router(profile.router, prefix="/profile", tags=["Profile & Settings"])
api_router.include_router(summaries.router, prefix="/summaries", tags=["Summaries"])
