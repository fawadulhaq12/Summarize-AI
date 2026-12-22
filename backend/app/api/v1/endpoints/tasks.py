import logging
from datetime import datetime, timezone
from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Header, HTTPException, Response
from app.core.supabase_client import get_supabase_admin_client
from app.services import study_notification_grants
from httpx import HTTPError
from postgrest import SyncPostgrestClient
from postgrest.exceptions import APIError

from app.core.config import settings
from app.core.security import get_current_user
from app.schemas.task import TaskCompletion, TaskCreate, TaskInput, TaskRecord

router = APIRouter()
logger = logging.getLogger(__name__)
FIELDS = "id,title,description,category,priority,due_date,due_at,reminder_at,created_at,is_completed,completed_at"


def task_user(user: Annotated[dict, Depends(get_current_user)], x_task_owner: Annotated[str | None, Header()] = None):
    if x_task_owner is not None and x_task_owner != user["id"]:
        raise HTTPException(401, "Your account changed. Reopen Daily Tasks and try again.")
    return user


User = Annotated[dict, Depends(task_user)]


def task_database(user: User):
    # Scope every database request to the verified caller, so Postgres enforces RLS too.
    try:
        with SyncPostgrestClient(
            f"{settings.SUPABASE_URL.rstrip('/')}/rest/v1",
            headers={"apikey": settings.SUPABASE_ANON_KEY, "Authorization": f"Bearer {user['token']}"},
            timeout=10,
            retry_enabled=False,
        ) as client:
            yield client
    except (APIError, HTTPError, ValueError) as error:
        code = getattr(error, "code", None)
        safe_code = code if isinstance(code, str) and code.isascii() and code.isalnum() and len(code) <= 8 else "-"
        if safe_code in {"PGRST301", "PGRST303"}:
            raise HTTPException(401, "Your session expired. Sign in again.") from None
        if (
            safe_code == "23514"
            and "tasks_priority_check" in (getattr(error, "message", "") or "")
        ):
            raise HTTPException(
                409,
                "None is unavailable on this server. Choose another priority until the task database is updated.",
            ) from None
        logger.warning("Task storage was unavailable: error_type=%s code=%s", type(error).__name__, safe_code)
        raise HTTPException(503, "Task storage is unavailable. Please try again.") from None


Database = Annotated[SyncPostgrestClient, Depends(task_database)]


def read_task(db, owner, task_id):
    rows = db.from_("tasks").select(FIELDS).eq("user_id", owner).eq("id", str(task_id)).limit(1).execute().data
    if not rows:
        raise HTTPException(404, "This task is no longer available.")
    return rows[0]


def fields(task):
    row = task.model_dump(mode="json", exclude={"id"})
    row["description"] = row["description"] or None
    row["category"] = row["category"] or None
    return row


def has_elapsed_schedule(task, now):
    return any(stamp is not None and stamp <= now for stamp in (task.due_at, task.reminder_at))


def validate_schedule(task, now, previous=None):
    for name, message in (
        ("due_at", "Choose a time that is still ahead."),
        ("reminder_at", "Choose a future reminder or remove it."),
    ):
        stamp = getattr(task, name)
        old = previous.get(name) if previous else None
        if stamp is not None and stamp <= now and (old is None or stamp != datetime.fromisoformat(old)):
            raise HTTPException(422, message)


def read_created_task(db, owner, task):
    existing = read_task(db, owner, task.id)
    normalized = TaskInput.model_validate({name: existing[name] for name in TaskInput.model_fields})
    requested = TaskInput.model_validate(fields(task))
    if requested != normalized:
        raise HTTPException(409, "This task was already saved with earlier details. Refresh your tasks and edit it.")
    return existing


@router.get("", response_model=list[TaskRecord])
def list_tasks(user: User, db: Database):
    result = []
    page_size = 500
    while True:
        page = (
            db.from_("tasks").select(FIELDS).eq("user_id", user["id"])
            .order("created_at", desc=True).order("id").range(len(result), len(result) + page_size - 1)
            .execute().data
        )
        result.extend(page)
        if len(page) < page_size:
            return result


@router.get("/reminder-history")
def reminder_history(user: User):
    from app.services.study_web_push import task_reminder_history
    try:
        return task_reminder_history(user["id"])
    except Exception:
        raise HTTPException(503, "Task reminder history is temporarily unavailable.") from None


@router.post("", response_model=TaskRecord, status_code=201)
def create_task(task: TaskCreate, user: User, db: Database):
    owner = user["id"]
    # A retry can arrive after the deadline, so check for a prior insert first.
    now = datetime.now(timezone.utc)
    if has_elapsed_schedule(task, now):
        try:
            return read_created_task(db, owner, task)
        except HTTPException as error:
            if error.status_code != 404:
                raise
            validate_schedule(task, now)
    rows = (
        db.from_("tasks")
        .upsert({**fields(task), "id": str(task.id), "user_id": owner},
                on_conflict="user_id,id", ignore_duplicates=True)
        .select(FIELDS).execute().data
    )
    return rows[0] if rows else read_created_task(db, owner, task)


@router.patch("/{task_id}", response_model=TaskRecord)
def edit_task(task_id: UUID, task: TaskInput, user: User, db: Database):
    owner = user["id"]
    now = datetime.now(timezone.utc)
    if has_elapsed_schedule(task, now):
        validate_schedule(task, now, read_task(db, owner, task_id))
    rows = (
        db.from_("tasks").update(fields(task)).eq("user_id", owner)
        .eq("id", str(task_id)).select(FIELDS).execute().data
    )
    if not rows:
        raise HTTPException(404, "This task is no longer available.")
    return rows[0]


@router.patch("/{task_id}/completion", response_model=TaskRecord)
def complete_task(task_id: UUID, completion: TaskCompletion, user: User, db: Database):
    owner = user["id"]
    completed = completion.is_completed
    rows = (
        db.from_("tasks").update({
            "is_completed": completed,
            "completed_at": datetime.now(timezone.utc).isoformat() if completed else None,
        }).eq("user_id", owner).eq("id", str(task_id)).eq("is_completed", not completed)
        .select(FIELDS).execute().data
    )
    return rows[0] if rows else read_task(db, owner, task_id)


@router.delete("/{task_id}", status_code=204)
def delete_task(task_id: UUID, user: User, db: Database):
    db.from_("tasks").delete(returning="minimal").eq("user_id", user["id"]).eq("id", str(task_id)).execute()
    return Response(status_code=204)


REMINDER_FIELDS = "user_id,id,title,due_at,reminder_at,is_completed"


def current_reminder(task_id: UUID, grant: str):
    now = datetime.now(timezone.utc)
    owner_id, due = study_notification_grants.verify(grant, task_id, task_id, now, purpose="task-reminder")
    try:
        db = get_supabase_admin_client()
        rows = db.table("tasks").select(REMINDER_FIELDS).eq("user_id", owner_id).eq("id", str(task_id)).limit(1).execute().data
    except Exception:
        raise HTTPException(503, "Task reminder storage is temporarily unavailable.") from None
    if not rows or not rows[0]["reminder_at"] or int(datetime.fromisoformat(rows[0]["reminder_at"]).timestamp()) != due:
        raise HTTPException(410, "This reminder is no longer scheduled.")
    return db, rows[0], now


@router.post("/{task_id}/reminder-delivery")
def reminder_delivery(task_id: UUID, grant: Annotated[str, Header(alias="X-Task-Reminder-Grant")] = ""):
    _, task, now = current_reminder(task_id, grant)
    due = datetime.fromisoformat(task["reminder_at"])
    return {"allowed": not task["is_completed"] and 0 <= (now - due).total_seconds() <= 120,
            "title": task["title"], "at": task["reminder_at"]}


@router.post("/{task_id}/reminder-complete", status_code=204)
def reminder_complete(task_id: UUID, grant: Annotated[str, Header(alias="X-Task-Reminder-Grant")] = ""):
    db, task, now = current_reminder(task_id, grant)
    if not task["is_completed"]:
        try:
            updated = db.table("tasks").update({"is_completed": True, "completed_at": now.isoformat()}) \
                .eq("user_id", task["user_id"]).eq("id", str(task_id)).eq("reminder_at", task["reminder_at"]) \
                .eq("is_completed", False).select("id").execute().data
            if not updated:
                _, latest, _ = current_reminder(task_id, grant)
                if not latest["is_completed"]:
                    raise HTTPException(409, "This task changed. Open it to review.")
        except HTTPException:
            raise
        except Exception:
            raise HTTPException(503, "Task completion could not be saved. Try again.") from None
    return Response(status_code=204)
