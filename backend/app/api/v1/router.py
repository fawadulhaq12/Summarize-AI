from fastapi import APIRouter
from app.api.v1.endpoints import auth, documents, health, profile, study_plans, study_push, summaries, tasks
from app.api.v1.endpoints import learning_practice
from app.api.v1.endpoints import notifications

api_router = APIRouter()

# Mount feature endpoints
api_router.include_router(health.router, prefix="", tags=["Health"])
api_router.include_router(auth.router, prefix="/auth", tags=["Authentication"])
api_router.include_router(profile.router, prefix="/profile", tags=["Profile & Settings"])
api_router.include_router(summaries.router, prefix="/summaries", tags=["Summaries"])
api_router.include_router(documents.router, prefix="/documents", tags=["Documents"])
api_router.include_router(study_plans.router, prefix="/study-plans", tags=["Study Planner"])
api_router.include_router(tasks.router, prefix="/tasks", tags=["Tasks"])
api_router.include_router(study_push.router, prefix="/study-push", tags=["Study Notifications"])
api_router.include_router(learning_practice.router, prefix="/practice", tags=["Learning Practice"])
api_router.include_router(notifications.router, prefix="/notifications", tags=["Notifications"])
