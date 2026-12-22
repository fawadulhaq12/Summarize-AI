import base64
import json
from datetime import datetime, timedelta, timezone
from time import sleep
from uuid import uuid4
from types import SimpleNamespace

from app.core.config import settings
from app.services import study_web_push as push
from app.services.study_material import gemini_quota
from app.api.v1.endpoints import study_plans


def subscription():
    return {
        "endpoint": "https://fcm.googleapis.com/fcm/send/test",
        "keys": {
            "auth": push.encoded(bytes(16)),
            "p256dh": push.encoded(bytes(65)),
        },
    }


def test_only_chrome_push_destination_is_accepted():
    data = subscription()
    assert push.valid_subscription(data)
    for endpoint in ("http://fcm.googleapis.com/fcm/send/test",
                     "https://fcm.googleapis.com.example.org/fcm/send/test",
                     "https://fcm.googleapis.com/fcm/send/test?param=1"):
        assert not push.valid_subscription({**data, "endpoint": endpoint})


def test_persistent_key_owner_and_duplicate_dispatch(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "study.db")
    data = subscription()
    owner, other, revision = (str(uuid4()) for _ in range(3))
    push.register(owner, data, revision)
    public_key = push.public_key()
    assert len(base64.urlsafe_b64decode(public_key + "==")) == 65
    assert push.public_key() == public_key
    assert not push.subscriptions(other)
    assert push.registered(owner, data["endpoint"])
    assert not push.registered(other, data["endpoint"])
    sub = push.subscriptions(owner)[0]
    calls = []
    monkeypatch.setattr(push, "webpush", lambda *args, **kwargs:
                        calls.append(kwargs["data"]) or SimpleNamespace(status_code=201))
    assert push.dispatch(sub, "slot", {"mode": "quiz"}) == "accepted"
    assert push.dispatch(sub, "slot", {"mode": "quiz"}) == "duplicate"
    push.remove(other, data["endpoint"])
    assert push.subscriptions(owner)
    push.remove(owner, data["endpoint"])
    assert not push.registered(owner, data["endpoint"])
    assert push.dispatch(sub, "later", {"mode": "quiz"}) == "cancelled"
    assert len(calls) == 1


def test_stale_browser_protocol_cannot_receive_scheduled_delivery(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "study.db")
    owner = str(uuid4())
    data = subscription()
    push.register(owner, data, str(uuid4()), policy_version=1)
    assert not push.registered(owner, data["endpoint"])
    assert not push.subscriptions(current_policy=True)
    push.register(owner, data, str(uuid4()), policy_version=2)
    assert push.registered(owner, data["endpoint"])
    assert len(push.subscriptions(current_policy=True)) == 1


def test_due_worker_handoff_is_timely_and_sends_once(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "study.db")
    owner = str(uuid4())
    push.register(owner, subscription(), str(uuid4()), policy_version=2)
    due = datetime.now(timezone.utc) + timedelta(seconds=.4)
    minute = due.hour * 60 + due.minute
    row = {"status": "active", "id": str(uuid4()), "source_id": str(uuid4()), "title": "Study",
           "config": {"reminders": True, "content_type": "summary", "timezone": "UTC",
                      "window_start": minute, "window_end": min(1439, minute + 1)}, "progress": {},
           "sessions": [{"id": "ready", "at": due.isoformat(), "mode": "summary", "items": [{"title": "Ready"}]},
                        {"id": "pending", "at": due.isoformat(), "mode": "summary", "items": []}]}
    monkeypatch.setattr(study_plans, "user_plans", lambda _: [row])
    monkeypatch.setattr(study_plans, "delivery_preferences", lambda _: {"smart_revision": False})
    monkeypatch.setattr(study_plans, "delivery_records", lambda _: {})
    monkeypatch.setattr(push, "preview_material", lambda _plan, session, _sub: {
        "mode": session["mode"], "items": session["items"],
    })
    called = []
    monkeypatch.setattr(push, "webpush", lambda *_args, **kwargs:
                        called.append((datetime.now(timezone.utc), json.loads(kwargs["data"])))
                        or SimpleNamespace(status_code=201))
    push.sweep()
    assert not called
    sleep(max(0, (due - datetime.now(timezone.utc)).total_seconds()))
    push.sweep()
    push.sweep()
    instant, payload = called[0]
    assert len(called) == 1 and payload["items"] == [{"title": "Ready"}]
    assert timedelta(0) <= instant - due < timedelta(seconds=2)
    print(f"Due-to-transport handoff: {(instant - due).total_seconds() * 1000:.0f} ms")


def test_receipt_keeps_push_acceptance_separate_from_presentation(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "study.db")
    owner = str(uuid4())
    push.register(owner, subscription(), str(uuid4()))
    messages = []
    monkeypatch.setattr(push, "webpush", lambda *args, **kwargs:
                        messages.append(kwargs) or SimpleNamespace(status_code=201))
    sub = push.subscriptions(owner)[0]
    assert push.dispatch(sub, "quiz/1", {"mode": "quiz"}) == "accepted"
    assert messages[0]["headers"]["Urgency"] == "high"
    receipt = json.loads(messages[0]["data"])["receipt"]
    with push.connection() as db:
        assert db.execute("SELECT state, presented FROM study_push_receipts").fetchone()[:] == ("accepted", None)
    assert not push.acknowledge(receipt, "interacted")
    assert push.acknowledge(receipt, "received")
    assert push.acknowledge(receipt, "presented")
    assert not push.acknowledge(receipt, "failed")
    assert push.acknowledge(receipt, "interacted")
    with push.connection() as db:
        assert db.execute("SELECT presented, interacted FROM study_push_receipts").fetchone()["interacted"]


def test_task_reminder_history_is_owner_scoped_and_requires_presentation(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "study.db")
    owner, task_id = str(uuid4()), str(uuid4())
    now = datetime.now(timezone.utc)
    push.register(owner, subscription(), str(uuid4()))
    sub = push.subscriptions(owner)[0]
    sent = []
    monkeypatch.setattr(push, "webpush", lambda *args, **kwargs:
                        sent.append(json.loads(kwargs["data"])) or SimpleNamespace(status_code=201))
    assert push.dispatch(sub, f"task/{task_id}/{now.isoformat()}",
                         {"mode": "task", "task": task_id, "at": now.isoformat()}) == "accepted"
    receipt = sent[0]["receipt"]
    key = f"task:{task_id}:{round(now.timestamp() * 1000)}"
    assert push.task_reminder_history(owner) == []
    assert push.acknowledge(receipt, "presented")
    history = push.task_reminder_history(owner)
    assert len(history) == 1 and history[0]["id"] == key and history[0]["read"] is False
    assert history[0]["task_id"] == task_id and datetime.fromisoformat(history[0]["received_at"]) >= now
    assert push.task_reminder_history(str(uuid4())) == []
    assert push.acknowledge(receipt, "interacted")
    assert push.task_reminder_history(owner) == [{**history[0], "read": True}]
    second = str(uuid4())
    assert push.dispatch(sub, f"task/{second}/{now.isoformat()}",
                         {"mode": "task", "task": second, "at": now.isoformat()}) == "accepted"
    # A quick click can reach the backend before the presentation receipt.
    assert push.acknowledge(sent[-1]["receipt"], "interacted")
    assert all(item["read"] for item in push.task_reminder_history(owner))
    assert len(push.task_reminder_history(owner)) == 2


def test_only_one_provider_rejection_retry_uses_same_topic(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "study.db")
    now = datetime.now(timezone.utc)
    monkeypatch.setattr(push, "time", lambda: now.timestamp())
    owner = str(uuid4())
    push.register(owner, subscription(), str(uuid4()))
    sub = push.subscriptions(owner)[0]
    headers = []

    def unavailable(*args, **kwargs):
        headers.append(kwargs["headers"])
        raise push.WebPushException("Provider unavailable", response=SimpleNamespace(
            status_code=503, headers={"Retry-After": "6"},
        ))

    monkeypatch.setattr(push, "webpush", unavailable)
    payload = {"mode": "quiz", "deliverUntil": (now + timedelta(minutes=1)).isoformat()}
    assert push.dispatch(sub, "quiz/1", payload) == "retry"
    assert push.dispatch(sub, "quiz/1", payload) == "duplicate"
    now += timedelta(seconds=7)
    assert push.dispatch(sub, "quiz/1", payload) == "failed"
    assert push.dispatch(sub, "quiz/1", payload) == "duplicate"
    assert headers[0]["Topic"] == headers[1]["Topic"]


def test_gemini_quota_uses_structured_daily_and_retry_hints():
    error = SimpleNamespace(details={"error": {"details": [
        {"@type": "type.googleapis.com/google.rpc.QuotaFailure",
         "violations": [{"quotaId": "GenerateRequestsPerDayPerProjectPerModel-FreeTier"}]},
        {"@type": "type.googleapis.com/google.rpc.RetryInfo", "retryDelay": "315.2s"},
    ]}}, response=SimpleNamespace(headers={"Retry-After": "10"}))
    assert gemini_quota(error) == (True, 315.2)
    error.details["error"]["details"][0]["violations"][0]["quotaId"] = "GenerateRequestsPerMinute"
    assert gemini_quota(error) == (False, 315.2)
