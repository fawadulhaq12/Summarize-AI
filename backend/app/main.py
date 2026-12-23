import logging
from contextlib import asynccontextmanager
from concurrent.futures import ThreadPoolExecutor
from threading import Event, Thread
from fastapi import FastAPI, Request, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from app.api.v1.router import api_router
from app.core.config import settings
from app.services import study_web_push, study_creation_jobs
from app.api.v1.endpoints.study_plans import run_creation_job
from app.services.study_material import LEGACY_ASSIGNMENT_ERROR, VERIFICATION_ERROR

logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(app):
    stop = Event()

    def run_study_push():
        while not stop.wait(1):
            try:
                study_web_push.sweep()
            except Exception as error:
                logger.warning("Study notification dispatch unavailable (%s)", type(error).__name__)

    def run_task_push():
        while not stop.wait(5):
            try:
                study_web_push.sweep_tasks()
            except Exception as error:
                logger.warning("Task notification dispatch unavailable (%s)", type(error).__name__)

    if study_web_push.enabled():
        Thread(target=run_study_push, name="study-web-push", daemon=True).start()
        Thread(target=run_task_push, name="task-web-push", daemon=True).start()

    def prepare_plans():
        with ThreadPoolExecutor(max_workers=2, thread_name_prefix="study-creation") as pool:
            running = {}
            legacy_recovered = False
            while not stop.is_set():
                study_creation_jobs.wake_worker.wait(1)
                study_creation_jobs.wake_worker.clear()
                if stop.is_set():
                    break
                running = {key: future for key, future in running.items() if not future.done()}
                try:
                    if not legacy_recovered:
                        study_creation_jobs.recover_legacy_verification_failures(
                            VERIFICATION_ERROR, LEGACY_ASSIGNMENT_ERROR,
                        )
                        legacy_recovered = True
                    for owner, plan_id in study_creation_jobs.runnable():
                        if len(running) >= 2:
                            break
                        if (owner, plan_id) not in running:
                            running[owner, plan_id] = pool.submit(run_creation_job, owner, plan_id)
                except Exception as error:
                    logger.warning("Study preparation queue unavailable (%s)", type(error).__name__)

    if settings.APP_ENV != "test":
        Thread(target=prepare_plans, name="study-creation-queue", daemon=True).start()
    try:
        yield
    finally:
        stop.set()
        study_creation_jobs.wake_worker.set()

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
    allow_origins=settings.allowed_origins,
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
