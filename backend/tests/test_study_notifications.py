from datetime import datetime, timedelta, timezone
from types import SimpleNamespace
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

from app.api.v1.endpoints import study_plans
from app.main import app
from app.services import study_notification_grants as grants


@pytest.fixture
def notifications(monkeypatch):
    monkeypatch.setattr(grants.settings, "SUPABASE_SERVICE_ROLE_KEY", "fixture-not-a-supabase-key")
    owner = str(uuid4())
    clock = [datetime(2032, 8, 4, 11, tzinfo=timezone.utc)]
    identity = [owner]
    records = {}
    updates = []

    def seed(mode, items):
        session = {"id": str(uuid4()), "at": (clock[0] + timedelta(minutes=15)).isoformat(),
                   "mode": mode, "preview": "Preview", "items": items}
        row = {"id": str(uuid4()), "user_id": owner, "title": "Notes", "status": "active",
               "source_id": str(uuid4()), "sessions": [session], "progress": {},
               "config": {"content_type": mode, "reminders": True, "timezone": "UTC"}}
        records[row["id"]] = row
        return row, session

    def lookup(table, user_id, plan_id):
        assert table == "study_plans"
        row = records.get(str(plan_id))
        return row if row and row["user_id"] == user_id else None

    def update(row, changes):
        updates.append(row["id"])
        row.update(changes)
        return row

    monkeypatch.setattr(study_plans, "utc_now", lambda: clock[0])
    monkeypatch.setattr(study_plans, "row", lookup)
    monkeypatch.setattr(study_plans, "update", update)
    monkeypatch.setattr(study_plans, "delivery_records", lambda user_id: {})
    monkeypatch.setattr(study_plans, "user_plans", lambda user_id: [
        row for row in records.values() if row["user_id"] == user_id and row["status"] != "deleted"
    ])
    app.dependency_overrides[study_plans.owner] = lambda: identity[0]
    try:
        with TestClient(app) as client:
            yield client, seed, clock, identity, updates
    finally:
        app.dependency_overrides.pop(study_plans.owner, None)


def path(row, session):
    return f"/api/v1/study-plans/{row['id']}/sessions/{session['id']}"


def bundle(client):
    response = client.get("/api/v1/study-plans/events?notification_material=true")
    assert response.headers["Cache-Control"] == "no-store"
    return response.json()[0]["notification"]


def test_delivery_window_and_progress_expiry_are_separate(notifications):
    client, seed, *_ = notifications
    row, _ = seed("summary", [{"id": "1", "title": "Test", "paragraphs": ["Revision"]}])
    row["config"]["window_end"] = 11 * 60 + 15
    event = client.get("/api/v1/study-plans/events?notification_material=true").json()[0]
    assert event["delivery_deadline"] == "2032-08-04T11:16:00+00:00"
    assert event["expires_at"] == "2032-08-05T00:00:00+00:00"


@pytest.mark.parametrize(("platform", "window_end", "expected_minutes"), [
    ("web", 12 * 60, 2),
    ("android", 12 * 60, 46),
    ("android", 11 * 60 + 16, 2),
    ("android", 14 * 60, 60),
])
def test_delivery_reservation_stays_inside_platform_and_window_deadline(notifications, monkeypatch, platform, window_end, expected_minutes):
    _, seed, clock, *_ = notifications
    row, session = seed("summary", [{"id": "1", "title": "Test", "paragraphs": ["Revision"]}])
    row["config"]["window_end"] = window_end
    clock[0] = datetime.fromisoformat(session["at"])
    captured = {}
    monkeypatch.setattr(study_plans, "delivery_preferences", lambda owner: {"daily_limit": None})
    def reserve(name, params):
        assert name == "reserve_study_delivery"
        captured.update(params)
        return SimpleNamespace(execute=lambda: SimpleNamespace(data="allowed"))
    monkeypatch.setattr(study_plans, "database", lambda: SimpleNamespace(rpc=reserve))
    assert study_plans.reserve_delivery(row, session, platform) == "allowed"
    assert datetime.fromisoformat(captured["p_deadline"]) == clock[0] + timedelta(minutes=expected_minutes)


@pytest.mark.parametrize(("mode", "content", "fields"), [
    ("flashcards", {"front": "Term", "back": "Definition"}, {"id", "front", "back"}),
    ("summary", {"title": "Heading", "paragraphs": ["Revision material"]}, {"id", "title", "paragraphs"}),
    ("keyPoints", {"point": "An important point"}, {"id", "point"}),
])
def test_material_and_review_round_trip(notifications, mode, content, fields):
    client, seed, clock, identity, updates = notifications
    row, session = seed(mode, [dict(id="1", evidence="Private excerpt", **content),
                               dict(id="2", evidence="Private excerpt", **content)])
    assert "notification" not in client.get("/api/v1/study-plans/events").json()[0]
    material = bundle(client)
    assert material["owner"] == identity[0]
    assert set(material["items"][0]) == fields
    route = path(row, session)
    headers = {"X-Study-Progress-Grant": material["grant"]}
    progress_path = f"{route}/notification-progress"
    assert client.put(progress_path, json={"reviewed": ["1"]}, headers=headers).status_code == 401
    clock[0] += timedelta(minutes=15)
    assert client.put(progress_path, json={"reviewed": ["1"]}, headers=headers).status_code == 204
    assert client.put(progress_path, json={"reviewed": ["1"]}, headers=headers).status_code == 204
    assert len(updates) == 1
    # A queued interaction can sync after the notification's local display deadline.
    clock[0] += timedelta(days=2)
    assert client.put(progress_path, json={"reviewed": ["2"]}, headers=headers).status_code == 204
    assert client.get(route).json()["progress"]["completed"] is True
    assert client.get(route).json()["progress"]["reviewed"] == ["1", "2"]
    identity[0] = str(uuid4())
    assert client.get(route).status_code == 404
    assert client.get("/api/v1/study-plans/events?notification_material=true").json() == []


@pytest.mark.parametrize(("quiz_type", "correct", "incorrect"), [
    ("Single-Answer Multiple Choice", [0], [1]),
    ("Multiple-Answer Multiple Choice", [0, 2], [0, 1]),
    ("True / False", [0], [1]),
])
def test_quiz_attempts_are_scored_once_and_keep_the_in_app_review(notifications, quiz_type, correct, incorrect):
    client, seed, clock, _, updates = notifications
    options = ["A", "B"] if quiz_type == "True / False" else ["A", "B", "C", "D"]
    row, session = seed("quiz", [
        {"id": str(i), "question": f"Question {i}", "options": options, "correct": correct,
         "explanation": "Grounded explanation.", "evidence": "Evidence"} for i in (1, 2)
    ])
    session["quiz_type"] = quiz_type
    route = path(row, session)
    material = bundle(client)
    assert "correct" not in client.get(route).json()["items"][0]
    assert material["items"][0]["correct"] == correct
    assert material["multipleAnswers"] == (len(correct) > 1)
    clock[0] += timedelta(minutes=15)
    headers = {"X-Study-Progress-Grant": material["grant"]}
    progress_path = f"{route}/notification-progress"
    assert client.put(progress_path, json={"answers": {"1": [7]}}, headers=headers).status_code == 422
    assert client.put(progress_path, json={"answers": {"1": correct}}, headers=headers).status_code == 204
    assert client.put(progress_path, json={"answers": {"1": incorrect}}, headers=headers).status_code == 204
    partial = client.get(route).json()
    assert partial["progress"]["answers"] == {"1": correct}
    assert partial["progress"]["completed"] is False
    assert "correct" not in partial["items"][0]
    assert len(updates) == 1
    assert client.put(progress_path, json={"answers": {"2": incorrect}}, headers=headers).status_code == 204
    completed = client.get(route).json()
    assert completed["progress"]["completed"] is True
    assert completed["progress"]["score"] == 1
    assert completed["progress"]["out_of"] == 2
    assert completed["items"][0]["explanation"] == "Grounded explanation."
    assert "notification" not in client.get("/api/v1/study-plans/events?notification_material=true").json()[0]


def test_grant_cannot_change_owner_plan_session_or_schedule(notifications):
    client, seed, clock, _, updates = notifications
    row, session = seed("keyPoints", [{"id": "1", "point": "A point"}])
    grant = bundle(client)["grant"]
    route = f"{path(row, session)}/notification-progress"
    clock[0] += timedelta(minutes=16)
    payload = {"reviewed": ["1"]}
    header = "X-Study-Progress-Grant"
    assert client.put(route, json=payload).status_code == 401
    assert client.put(route, json=payload, headers={header: str(uuid4()) + grant[36:]}).status_code == 401
    assert client.put(route.replace(row["id"], str(uuid4())), json=payload, headers={header: grant}).status_code == 401
    assert client.put(route.replace(session["id"], str(uuid4())), json=payload, headers={header: grant}).status_code == 401
    row["status"] = "paused"
    assert client.put(route, json=payload, headers={header: grant}).status_code == 410
    row["status"] = "active"
    session["at"] = (clock[0] - timedelta(minutes=2)).isoformat()
    assert client.put(route, json=payload, headers={header: grant}).status_code == 410
    clock[0] += timedelta(days=8)
    assert client.put(route, json=payload, headers={header: grant}).status_code == 401
    assert updates == []


def test_pause_persists_elapsed_sessions_and_does_not_affect_other_plan(notifications):
    client, seed, clock, _, _ = notifications
    paused, first = seed("keyPoints", [{"id": "1", "point": "A point"}])
    current, second = seed("keyPoints", [{"id": "2", "point": "Another point"}])
    paused["sessions"].append({**first, "id": str(uuid4()), "at": (clock[0] + timedelta(hours=2)).isoformat()})
    root = f"/api/v1/study-plans/{paused['id']}"
    assert client.patch(root + "/status", json={"status": "paused"}).status_code == 200
    clock[0] += timedelta(minutes=30)
    assert client.get(root).json()["events"][0]["status"] == "paused"
    assert client.get(f"/api/v1/study-plans/{current['id']}").json()["status"] == "active"
    assert client.patch(root + "/status", json={"status": "active"}).status_code == 409
    resumed = client.patch(root + "/status", json={"status": "active", "confirm_remaining": True}).json()
    assert [event["status"] for event in resumed["events"]] == ["paused", "scheduled"]
