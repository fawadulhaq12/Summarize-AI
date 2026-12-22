from fastapi.testclient import TestClient
from datetime import datetime, timezone
from uuid import uuid4

from app.core.config import settings
from app.core.security import get_current_user
from app.main import app


def test_inbox_preferences_are_durable_and_owner_scoped(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "inbox.db")
    identity = ["owner"]
    app.dependency_overrides[get_current_user] = lambda: {"id": identity[0]}
    try:
        with TestClient(app) as client:
            url = "/api/v1/notifications/state"
            key = "summary:original"
            assert client.get(url).json() == {}
            assert client.patch(url, json={"ids": [key], "read": True}).status_code == 200
            assert client.patch(url, json={"ids": [key], "read": False}).status_code == 200
            assert client.patch(url, json={"ids": [key], "read": True, "only_if_unset": True}).status_code == 200
            assert client.patch(url, json={"ids": [key], "hidden": True}).status_code == 200
            assert client.get(url).json() == {key: {"read": False, "hidden": True}}
            identity[0] = "other"
            assert client.get(url).json() == {}
            assert client.patch(url, headers={"X-Notification-Owner": "owner"}, json={"ids": [key], "read": True}).status_code == 401
            identity[0] = "owner"
            assert client.get(url).json() == {key: {"read": False, "hidden": True}}
    finally:
        app.dependency_overrides.pop(get_current_user, None)


def test_native_task_receipt_sync_reuses_one_owner_scoped_history_record(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "inbox.db")
    identity = ["owner"]
    app.dependency_overrides[get_current_user] = lambda: {"id": identity[0]}
    try:
        with TestClient(app) as client:
            task_id = str(uuid4())
            now = datetime.now(timezone.utc)
            receipt = {"id": f"task:{task_id}:{int(now.timestamp() * 1000)}", "task_id": task_id,
                       "received_at": now.isoformat(), "read": False}
            root = "/api/v1/notifications/task-receipts"
            assert client.post(root, json=[receipt]).status_code == 200
            assert client.post(root, json=[{**receipt, "read": True}]).status_code == 200
            assert client.post(root, json=[receipt]).status_code == 200
            assert client.get("/api/v1/tasks/reminder-history").json() == [{**receipt, "read": True}]
            identity[0] = "other"
            assert client.get("/api/v1/tasks/reminder-history").json() == []
    finally:
        app.dependency_overrides.pop(get_current_user, None)
