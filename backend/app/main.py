import logging
from contextlib import asynccontextmanager
from threading import Event, Thread
from fastapi import FastAPI, Request, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from app.api.v1.router import api_router
from app.core.config import settings
from app.services import study_web_push

logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(app):
    stop = Event()

    def run():
        while not stop.wait(5):
            try:
                study_web_push.sweep()
            except Exception as error:
                logger.warning("Study notification dispatch unavailable (%s)", type(error).__name__)

    if study_web_push.enabled():
        Thread(target=run, name="study-web-push", daemon=True).start()
    try:
        yield
    finally:
        stop.set()

# Initialize FastAPI application
app = FastAPI(
    title=settings.APP_NAME,
    description="Backend REST API for Summarize AI powered by FastAPI and Supabase.",
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc",
    openapi_url=f"{settings.API_V1_PREFIX}/openapi.json",
    lifespan=lifespan,
)

# CORS Middleware setup
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.CORS_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# Global Exception Handler
@app.exception_handler(Exception)
async def global_exception_handler(request: Request, exc: Exception):
    logger.error(f"Unhandled error processing request {request.method} {request.url}: {exc}", exc_info=True)
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content={
            "detail": "An internal server error occurred.",
            "error_type": exc.__class__.__name__,
        },
    )


# Root Endpoint
@app.get("/", tags=["Root"])
def root():
    return {
        "message": f"Welcome to {settings.APP_NAME}",
        "environment": settings.APP_ENV,
        "docs_url": "/docs",
        "api_v1_health": f"{settings.API_V1_PREFIX}/health",
    }


# Mount API v1 Router
app.include_router(api_router, prefix=settings.API_V1_PREFIX)
