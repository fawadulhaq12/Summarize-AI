from datetime import datetime, timedelta, timezone
from types import SimpleNamespace
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

from app.api.v1.endpoints import study_plans, study_push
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
    monkeypatch.setattr(study_plans, "user_plans", lambda user_id, include_deleted=False: [
        row for row in records.values() if row["user_id"] == user_id and (include_deleted or row["status"] != "deleted")
    ])
    app.dependency_overrides[study_plans.owner] = lambda: identity[0]
    try:
        with TestClient(app) as client:
            yield client, seed, clock, identity, updates
    finally:
        app.dependency_overrides.pop(study_plans.owner, None)


def path(row, session):
    return f"/api/v1/study-plans/{row['id']}/sessions/{session['id']}"


@pytest.mark.parametrize("mode", ["quiz", "flashcards", "summary", "keyPoints"])
def test_plan_reminder_toggle_preserves_sessions_and_progress(notifications, mode):
    client, seed, clock, identity, updates = notifications
    row, first = seed(mode, [{"id": "item"}])
    second = {**first, "id": str(uuid4()), "at": (clock[0] + timedelta(hours=1)).isoformat()}
    row["sessions"].append(second)
    row["progress"][first["id"]] = {"reviewed": ["item"]}
    endpoint = f"/api/v1/study-plans/{row['id']}/reminders"
    disabled = client.patch(endpoint, params={"enabled": False})
    assert disabled.status_code == 200
    assert all(not event["reminders"] for event in disabled.json()["events"])
    assert study_plans.reserve_delivery(row, first) == "inactive"
    assert row["sessions"] == [first, second]
    clock[0] += timedelta(minutes=20)
    enabled = client.patch(endpoint, params={"enabled": True})
    assert enabled.status_code == 200
    events = enabled.json()["events"]
    assert [event["reminders"] for event in events] == [False, True]
    assert study_plans.reserve_delivery(row, first) == "inactive"
    assert row["progress"][first["id"]]["reviewed"] == ["item"]
    assert row["sessions"] == [first, second]
    before = len(updates)
    assert client.patch(endpoint, params={"enabled": True}).status_code == 200
    assert len(updates) == before
    identity[0] = str(uuid4())
    assert client.patch(endpoint, params={"enabled": False}).status_code == 404


def bundle(client):
    response = client.get("/api/v1/study-plans/events?notification_material=true")
    assert response.headers["Cache-Control"] == "no-store"
    return response.json()[0]["notification"]


@pytest.mark.parametrize(("mode", "fields", "preview"), [
    ("summary", {"title": "Circuit", "paragraphs": ["Current describes charge flow."]}, "Current describes charge flow."),
    ("flashcards", {"front": "What flows?", "back": "Charge"}, "What flows?"),
    ("keyPoints", {"point": "Current is measured in amperes."}, "Current is measured in amperes."),
])
def test_learning_preview_and_review_progress_are_independent_of_delivery(notifications, monkeypatch, mode, fields, preview):
    client, seed, clock, _, updates = notifications
    row, session = seed(mode, [{"id": "1", **fields}, {"id": "2", **fields}])
    grant = bundle(client)["grant"]
    clock[0] = datetime.fromisoformat(session["at"])
    key = (row["id"], session["id"], clock[0])
    monkeypatch.setattr(study_plans, "delivery_records", lambda _: {
        key: {"state": "presented", "attempted_at": clock[0].isoformat()},
    })
    def current():
        return client.get("/api/v1/study-plans/events").json()[0]
    assert current()["status"] == "delivered"
    assert current()["learning_preview"] == preview
    assert current()["assigned_count"] == 2 and current()["reviewed_count"] == 0
    endpoint = path(row, session) + "/notification-progress"
    headers = {"X-Study-Progress-Grant": grant}
    assert client.put(endpoint, json={"reviewed": ["1"]}, headers=headers).status_code == 204
    assert current()["reviewed_count"] == 1 and current()["status"] == "delivered"
    assert client.put(endpoint, json={"reviewed": ["2"]}, headers=headers).status_code == 204
    assert current()["status"] == "completed" and current()["reviewed_count"] == 2
    assert client.get("/api/v1/study-plans/history").json()[0]["read"] is True
    assert client.put(endpoint, json={"reviewed": ["2"]}, headers=headers).status_code == 204
    assert len(updates) == 2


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
    assert partial["items"][0]["correct"] == correct
    assert partial["items"][0]["explanation"] == "Grounded explanation."
    assert "correct" not in partial["items"][1]
    assert len(updates) == 1
    assert client.put(progress_path, json={"answers": {"2": incorrect}}, headers=headers).status_code == 204
    completed = client.get(route).json()
    assert completed["progress"]["completed"] is True
    assert completed["progress"]["score"] == 1
    assert completed["progress"]["out_of"] == 2
    assert completed["items"][0]["explanation"] == "Grounded explanation."
    assert "notification" not in client.get("/api/v1/study-plans/events?notification_material=true").json()[0]


def test_direct_and_compact_quiz_answers_share_progress(notifications, monkeypatch):
    client, seed, clock, identity, updates = notifications
    monkeypatch.setattr(study_push, "require_local", lambda request: None)
    monkeypatch.setattr(study_push, "revise_future_material", lambda *_: None)
    monkeypatch.setattr(study_plans, "revise_future_material", lambda *_: None)
    first, second = str(uuid4()), str(uuid4())
    row, session = seed("quiz", [
        {"id": item_id, "question": "Which describes current?", "options": ["Charge flow", "Voltage", "Resistance", "Power"],
         "correct": [0], "explanation": "Current is charge flow.", "evidence": "Current is charge flow."}
        for item_id in (first, second)
    ])
    session["quiz_type"] = "Single-Answer Multiple Choice"
    grant = bundle(client)["grant"]
    subscription = {"owner": identity[0], "revision": str(uuid4())}
    preview = study_push.push.preview_material(row, session, subscription)
    assert preview["directQuiz"] is True
    assert preview["items"][0]["options"] == session["items"][0]["options"]
    assert "correct" not in preview["items"][0]
    clock[0] += timedelta(minutes=15)
    direct = f"/api/v1/study-push/answer/{row['id']}/{session['id']}"
    headers = {"X-Study-Progress-Grant": grant}
    answer = client.put(direct, json={"item": first, "answer": 0}, headers=headers)
    assert answer.status_code == 200
    assert answer.json()["next"]["id"] == second
    assert "correct" not in answer.json()["next"]
    repeat = client.put(direct, json={"item": first, "answer": 3}, headers=headers)
    assert repeat.json()["accepted"] == 0
    assert len(updates) == 1
    assert study_push.push.preview_material(row, session, subscription)["items"][0]["id"] == second
    compact = f"{path(row, session)}/progress?single_answer=true"
    saved = client.put(compact, json={"answers": {second: [1]}})
    assert saved.status_code == 200
    assert saved.json()["progress"]["completed"] is True
    assert saved.json()["progress"]["score"] == 1
    assert len(updates) == 2
    identity[0] = str(uuid4())
    assert client.put(compact, json={"answers": {second: [1]}}).status_code == 404


@pytest.mark.parametrize("selected", [0, 2])
def test_one_mcq_attempt_completes_immediately_and_cannot_be_overwritten(notifications, monkeypatch, selected):
    client, seed, clock, _, updates = notifications
    monkeypatch.setattr(study_push, "require_local", lambda request: None)
    monkeypatch.setattr(study_push, "revise_future_material", lambda *_: None)
    monkeypatch.setattr(study_plans, "revise_future_material", lambda *_: None)
    item_id = str(uuid4())
    item = {"id": item_id, "question": "Which describes current?",
            "options": ["Charge flow", "Voltage", "Resistance", "Power"],
            "correct": [0], "explanation": "Current is charge flow."}
    row, session = seed("quiz", [item])
    row["config"]["quiz_session_policy"] = "single_mcq"
    route = path(row, session)
    grant = bundle(client)["grant"]
    before = client.get(route).json()
    assert before["quiz_preview"]["options"] == item["options"]
    assert "correct" not in before["quiz_preview"] and "correct" not in before["items"][0]
    attempt = f"{route}/progress?single_answer=true"
    assert client.put(attempt, json={"answers": {item_id: [selected]}}).status_code == 409
    clock[0] += timedelta(minutes=15)
    if selected == 0:
        direct = f"/api/v1/study-push/answer/{row['id']}/{session['id']}"
        response = client.put(direct, json={"item": item_id, "answer": selected},
                              headers={"X-Study-Progress-Grant": grant})
        assert response.json()["completed"] is True and response.json()["correct"] == selected
    else:
        assert client.put(attempt, json={"answers": {item_id: [selected]}}).status_code == 200
    assert client.put(attempt, json={"answers": {item_id: [1]}}).status_code == 200
    saved = client.get(route).json()
    assert saved["status"] == "completed"
    assert saved["progress"]["score"] == int(selected == 0)
    assert saved["progress"]["answers"] == {item_id: [selected]}
    assert saved["quiz_preview"]["correct"] == [0]
    assert saved["quiz_preview"]["recorded_at"]
    assert len(updates) == 1


@pytest.mark.parametrize("selected", [0, 2])
def test_android_receives_only_the_authoritative_saved_answer(notifications, selected):
    client, seed, clock, _, updates = notifications
    item = {"id": str(uuid4()), "question": "What is current?",
            "options": ["Flow of charge", "Voltage", "Resistance"], "correct": [0]}
    row, session = seed("quiz", [item])
    row["config"]["quiz_session_policy"] = "single_mcq"
    route = path(row, session)
    headers = {"X-Study-Progress-Grant": bundle(client)["grant"]}
    clock[0] += timedelta(minutes=16)
    result_url = route + "/notification-progress?include_result=true"
    assert client.put(result_url, headers=headers, json={"answers": {item["id"]: [3]}}).status_code == 422
    for choice in [selected, 1]:
        response = client.put(result_url, headers=headers, json={"answers": {item["id"]: [choice]}})
        assert response.status_code == 200
        assert response.json() == {"answers": {item["id"]: [selected]}}
    saved = client.get(route).json()["progress"]
    assert saved["completed"] and saved["score"] == int(selected == 0)
    assert saved["item_recorded_at"][item["id"]]
    assert len(updates) == 1


def test_android_delivery_grant_retries_when_phone_clock_is_ahead(notifications):
    client, seed, clock, _, _ = notifications
    row, session = seed("keyPoints", [{"id": "1", "point": "A point"}])
    material = bundle(client)
    route = path(row, session) + "/delivery?platform=android"
    assert client.post(route, headers={"X-Study-Progress-Grant": material["deliveryGrant"]}).status_code == 425
    assert client.post(route, headers={"X-Study-Progress-Grant": material["grant"]}).status_code == 401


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


def test_inbox_only_counts_presented_reminders_and_persists_read_state(notifications, monkeypatch):
    client, seed, clock, identity, updates = notifications
    delivered, first = seed('summary', [{'topic': 'Cell membranes'}])
    second_plan, second = seed('summary', [{'topic': 'Cell transport'}])
    failed_plan, failed = seed('summary', [])
    upcoming_plan, upcoming = seed('summary', [])
    due = datetime.fromisoformat(first['at'])
    clock[0] = due + timedelta(minutes=3)
    upcoming['at'] = (clock[0] + timedelta(hours=1)).isoformat()
    first_stamp = due + timedelta(seconds=22)
    records = {
        (delivered['id'], first['id'], due): {'state': 'presented', 'attempted_at': first_stamp.isoformat()},
        (delivered['id'], first['id'], due - timedelta(days=1)): {'state': 'presented', 'attempted_at': (due - timedelta(days=1)).isoformat()},
        (second_plan['id'], second['id'], due): {'state': 'presented', 'attempted_at': due.isoformat()},
        (failed_plan['id'], failed['id'], due): {'state': 'failed'},
    }
    monkeypatch.setattr(study_plans, 'delivery_records', lambda _: records)
    root = '/api/v1/study-plans'
    inbox = client.get(root + '/history').json()
    assert [item['id'] for item in inbox] == [first['id'], second['id']]
    assert inbox[0]['topic'] == 'Cell membranes' and inbox[0]['received_at'] == first_stamp.isoformat()
    assert all(not item['read'] for item in inbox)
    delivered['progress'][first['id']] = {'completed': True}
    assert client.get(root + '/history').json()[0]['read'] is False
    item_url = f"{root}/{delivered['id']}/history/{first['id']}"
    assert client.patch(item_url).status_code == 200
    assert client.patch(item_url).status_code == 200
    assert updates == [delivered['id']]
    assert client.get(root + '/history').json()[0]['read']
    assert client.patch(item_url + '?read=false').status_code == 200
    assert client.get(root + '/history').json()[0]['read'] is False
    assert client.patch(root + '/history').status_code == 200
    assert all(item['read'] for item in client.get(root + '/history').json())
    assert upcoming['id'] not in upcoming_plan['progress']
    assert failed['id'] not in failed_plan['progress']
    identity[0] = str(uuid4())
    assert client.get(root + '/history').json() == []
    assert client.patch(item_url).status_code == 404
