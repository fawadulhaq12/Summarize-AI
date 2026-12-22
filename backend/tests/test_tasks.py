import json
from datetime import datetime, timedelta, timezone
from uuid import uuid4

import httpx
import jwt
import pytest
from fastapi.testclient import TestClient
from postgrest import SyncPostgrestClient

from app.api.v1.endpoints import tasks
from app.core.config import settings
from app.main import app

PATH = "/api/v1/tasks"


@pytest.fixture
def task_api(monkeypatch):
    """Exercise FastAPI, JWT verification and PostgREST request construction."""
    monkeypatch.setattr(settings, "SUPABASE_URL", "https://task-db.invalid")
    monkeypatch.setattr(settings, "SUPABASE_ANON_KEY", "test-public-key")
    monkeypatch.setattr(settings, "SUPABASE_JWT_SECRET", "test-only-signing-secret-long-enough-for-hs256")
    rows = {}
    calls = []
    status = {"fail": False}

    def database(request):
        assert request.url.path == "/rest/v1/tasks"
        assert request.headers["apikey"] == settings.SUPABASE_ANON_KEY
        claim = jwt.decode(
            request.headers["authorization"].split()[1],
            settings.SUPABASE_JWT_SECRET,
            algorithms=["HS256"],
            audience="authenticated",
        )
        owner = claim["sub"]
        method = request.method
        calls.append(method)
        params = request.url.params
        if status["fail"]:
            return httpx.Response(404, json={"code": "PGRST205", "message": "private upstream SQL details"})
        if status.get("old_priority_constraint") and method in {"POST", "PATCH"}:
            if json.loads(request.content).get("priority") == "none":
                return httpx.Response(400, json={
                    "code": "23514", "message": 'violates check constraint "tasks_priority_check"',
                })
        if method == "POST":
            assert "resolution=ignore-duplicates" in request.headers["prefer"]
            assert params["on_conflict"] == "user_id,id"
            record = json.loads(request.content)
            assert record.pop("user_id") == owner
            key = (owner, record["id"])
            if key in rows:
                return httpx.Response(201, json=[])
            record.update(created_at=datetime.now(timezone.utc).isoformat(), is_completed=False, completed_at=None)
            rows[key] = record
            return httpx.Response(201, json=[record])

        assert params["user_id"] == f"eq.{owner}"
        records = [row for key, row in rows.items() if key[0] == owner]
        if "id" in params:
            records = [row for row in records if f"eq.{row['id']}" == params["id"]]
        if "is_completed" in params:
            records = [row for row in records if row["is_completed"] == (params["is_completed"].lower() == "eq.true")]
        if method == "PATCH":
            changes = json.loads(request.content)
            for row in records:
                row.update(changes)
        if method == "DELETE":
            for row in records:
                del rows[(owner,row["id"])]
            return httpx.Response(204)
        return httpx.Response(200, json=records)

    def storage(base_url, *, headers, timeout, retry_enabled):
        client = httpx.Client(base_url=base_url, headers=headers, transport=httpx.MockTransport(database), timeout=timeout)
        return SyncPostgrestClient(base_url, headers=headers, http_client=client, retry_enabled=retry_enabled)

    monkeypatch.setattr(tasks, "SyncPostgrestClient", storage)

    def session(*, expired=False):
        owner = str(uuid4())
        token = jwt.encode({
            "sub": owner, "aud": "authenticated", "iss": settings.resolved_issuer,
            "exp": datetime.now(timezone.utc) + timedelta(minutes=-5 if expired else 5),
        }, settings.SUPABASE_JWT_SECRET, algorithm="HS256")
        return {"Authorization": f"Bearer {token}", "X-Task-Owner": owner}

    return TestClient(app), session, calls, status


def test_old_schema_explains_unsupported_none_priority(task_api):
    client, session, _, status = task_api
    headers = session()
    task_id = str(uuid4())
    status["old_priority_constraint"] = True
    response = client.post(PATH, headers=headers, json={"id": task_id, "title": "Read", "priority": "none"})
    assert response.status_code == 409
    assert response.json() == {
        "detail": "None is unavailable on this server. Choose another priority until the task database is updated.",
    }
    assert client.get(PATH, headers=headers).json() == []


def test_task_lifecycle_retries_and_owner_isolation(task_api):
    client, session, _, _ = task_api
    first = session()
    second = session()
    task_id = str(uuid4())
    task_url = f"{PATH}/{task_id}"
    assert client.get(PATH, headers=first).json() == []
    tomorrow = datetime.now(timezone.utc) + timedelta(days=1)
    payload = {
        "id": task_id, "title": "  Review lecture  ", "category": "Physics", "priority": "low",
        "description": "First draft", "due_date": tomorrow.date().isoformat(),
        "due_at": (tomorrow + timedelta(hours=1)).isoformat(), "reminder_at": tomorrow.isoformat(),
    }
    added = client.post(PATH, json=payload, headers=first)
    assert added.status_code == 201
    saved = added.json()
    assert saved["title"] == "Review lecture"
    assert saved["category"] == "Physics"
    assert client.post(PATH, json=payload, headers=first).json() == saved
    assert client.post(PATH, json={**payload, "title": "Different retry"}, headers=first).status_code == 409
    assert client.get(PATH, headers=first).json() == [saved]
    assert client.get(PATH, headers=second).json() == []
    assert client.patch(task_url, json={"title": "Access denied"}, headers=second).status_code == 404
    assert client.delete(task_url, headers=second).status_code == 204
    assert client.get(PATH, headers=first).json() == [saved]

    annotated = client.patch(task_url, json={"title": "Updated", "priority": "high"}, headers=first).json()
    assert annotated["id"] == task_id
    assert annotated["priority"] == "high"
    assert all(annotated[field] is None for field in ("description", "category", "due_date", "due_at", "reminder_at"))
    unprioritized = client.patch(task_url, json={"title": "Updated", "priority": "none"}, headers=first)
    assert unprioritized.status_code == 200 and unprioritized.json()["priority"] == "none"
    complete = client.patch(f"{task_url}/completion", json={"is_completed": True}, headers=first)
    assert complete.status_code == 200
    assert complete.json()["completed_at"] is not None
    assert client.patch(f"{task_url}/completion", json={"is_completed": True}, headers=first).json() == complete.json()
    reopened = client.patch(f"{task_url}/completion", json={"is_completed": False}, headers=first).json()
    assert not reopened["is_completed"] and reopened["completed_at"] is None
    assert TestClient(app).get(PATH, headers=first).json() == [reopened]
    assert client.delete(task_url, headers=first).status_code == 204
    assert client.delete(task_url, headers=first).status_code == 204
    assert TestClient(app).get(PATH, headers=first).json() == []


@pytest.mark.parametrize("changes", [
    {"title": "   \t"},
    {"title": "x" * 251},
    {"priority": "urgent"},
    {"due_at": "2030-03-08T11:22:00"},
    {"reminder_at": "2030-03-08T11:22:00Z"},
    {"due_date": "2030-03-08", "due_at": "2030-03-08T11:22:00Z", "reminder_at": "2030-03-08T11:23:00Z"},
    {"owner_id": str(uuid4())},
])
def test_invalid_input_never_reaches_storage(task_api, changes):
    client, session, calls, _ = task_api
    assert client.post(PATH, json={"id": str(uuid4()), "title": "Read", **changes}, headers=session()).status_code == 422
    assert not calls


def test_elapsed_due_time_is_rejected_without_changing_saved_deadline(task_api):
    client, session, _, _ = task_api
    owner = session()
    old = datetime.now(timezone.utc) - timedelta(hours=1)
    task = {"id": str(uuid4()), "title": "Review", "due_date": old.date().isoformat(),
            "due_at": old.isoformat()}
    rejected = client.post(PATH, headers=owner, json=task)
    assert rejected.status_code == 422
    assert rejected.json()["detail"] == "Choose a time that is still ahead."
    assert client.get(PATH, headers=owner).json() == []


def test_past_reminder_storage_failure_and_expired_auth(task_api, caplog):
    client, session, calls, storage = task_api
    owner = session()
    assert client.get(PATH).status_code == 401
    assert client.get(PATH, headers=session(expired=True)).status_code == 401
    assert client.get(PATH, headers={**owner, "X-Task-Owner": str(uuid4())}).status_code == 401
    assert not calls
    yesterday = datetime.now(timezone.utc) - timedelta(days=1)
    failed = client.post(PATH, headers=owner, json={
        "id": str(uuid4()), "title": "Read", "due_date": yesterday.date().isoformat(),
        "reminder_at": yesterday.isoformat(),
    })
    assert failed.status_code == 422
    assert failed.json()["detail"] == "Choose a future reminder or remove it."
    storage["fail"] = True
    response = client.get(PATH, headers=owner)
    assert response.status_code == 503
    assert response.json() == {"detail": "Task storage is unavailable. Please try again."}
    assert "PGRST205" in caplog.text
    assert "private upstream" not in caplog.text
