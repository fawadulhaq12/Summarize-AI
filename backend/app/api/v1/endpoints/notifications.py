"""Account-scoped inbox preferences for summary, task and system alerts."""

from typing import Annotated
from datetime import datetime, timedelta, timezone
from uuid import UUID

from fastapi import APIRouter, Body, Depends, Header, HTTPException
from pydantic import BaseModel, Field

from app.core.security import get_current_user
from app.services.study_creation_jobs import connection
from app.services.study_web_push import ensure_inbox_flags, save_native_task_receipts

router = APIRouter()


def owner(user: Annotated[dict, Depends(get_current_user)],
          x_notification_owner: Annotated[str | None, Header()] = None) -> str:
    user_id = str(user.get("id") or user.get("sub") or "")
    if not user_id or (x_notification_owner is not None and x_notification_owner != user_id):
        raise HTTPException(401, "Your account changed. Reopen notifications and try again.")
    return user_id


class FlagUpdate(BaseModel):
    ids: list[str] = Field(min_length=1, max_length=1000)
    read: bool | None = None
    hidden: bool | None = None
    only_if_unset: bool = False


class NativeTaskReceipt(BaseModel):
    id: str
    task_id: UUID
    received_at: datetime
    read: bool = False


@router.post("/task-receipts")
def sync_task_receipts(receipts: Annotated[list[NativeTaskReceipt], Body(max_length=1000)], user_id: Annotated[str, Depends(owner)]):
    for receipt in receipts:
        prefix = f"task:{receipt.task_id}:"
        if not receipt.id.startswith(prefix) or not receipt.id[len(prefix):].isdigit() or receipt.received_at.tzinfo is None:
            raise HTTPException(400, "Invalid task notification receipt.")
        if receipt.received_at > datetime.now(timezone.utc) + timedelta(minutes=5) or len(receipt.id) > 256:
            raise HTTPException(400, "Invalid task notification timestamp.")
    save_native_task_receipts(user_id, receipts)
    return {"ok": True}


@router.get("/state")
def get_flags(user_id: Annotated[str, Depends(owner)]):
    with connection() as db:
        ensure_inbox_flags(db)
        return {row["id"]: {key: bool(row[key]) if row[key] is not None else None for key in ("read", "hidden")}
                for row in db.execute("SELECT id,read,hidden FROM inbox_flags WHERE owner=?", (user_id,))}


@router.patch("/state")
def update_flags(payload: FlagUpdate, user_id: Annotated[str, Depends(owner)]):
    if payload.read is None and payload.hidden is None:
        raise HTTPException(400, "Choose a notification action.")
    if any(len(key) > 256 or not key.startswith(("task:", "summary:", "system:")) for key in payload.ids):
        raise HTTPException(400, "Invalid notification ID.")
    with connection() as db:
        ensure_inbox_flags(db)
        db.executemany("""INSERT INTO inbox_flags(owner,id,read,hidden) VALUES (?,?,?,?)
            ON CONFLICT(owner,id) DO UPDATE SET
            read=CASE WHEN ? THEN COALESCE(inbox_flags.read,excluded.read) ELSE COALESCE(excluded.read,inbox_flags.read) END,
            hidden=CASE WHEN ? THEN COALESCE(inbox_flags.hidden,excluded.hidden) ELSE COALESCE(excluded.hidden,inbox_flags.hidden) END""",
                       [(user_id, key, payload.read, payload.hidden, payload.only_if_unset, payload.only_if_unset) for key in set(payload.ids)])
    return {"ok": True}
