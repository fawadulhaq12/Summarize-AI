from datetime import datetime, timedelta, timezone
from uuid import uuid4

import pytest
from pydantic import ValidationError

from app.api.v1.endpoints.study_plans import event, reschedule_options
from app.schemas.study_plan import StudyDeliveryPreferences
from app.services.study_performance import assessment, daily_statistics, recommended_difficulty, should_yield_daily_capacity


def fixture(now, answers):
    plan_id, session_id = str(uuid4()), str(uuid4())
    items = [{"id": str(index), "reference": "Core concept", "correct": [0]} for index in range(len(answers))]
    session = {"id": session_id, "mode": "quiz", "at": (now - timedelta(minutes=10)).isoformat(), "items": items}
    config = {"content_type": "quiz", "quiz_difficulty": "Medium", "reminders": True, "timezone": "UTC",
              "start_date": now.date().isoformat(), "end_date": (now.date() + timedelta(days=1)).isoformat(),
              "window_start": 8*60, "window_end": 20*60, "frequency": 4, "interval": 30,
              "weekdays": list(range(1, 8))}
    plan = {"id": plan_id, "source_id": str(uuid4()), "title": "Source", "status": "active", "config": config,
            "sessions": [session], "progress": {session_id: {"answers": {str(i): [answer] for i, answer in enumerate(answers)},
            "recorded_at": now.isoformat(), "completed": True}}}
    return plan, session


@pytest.mark.parametrize("answers,weak,difficulty", [([1], False, "Medium"), ([1, 1, 0], True, "Medium"),
    ([1, 1, 1, 0, 1], True, "Easy"), ([0, 0, 0, 0, 0], False, "Hard")])
def test_evidence_threshold_and_difficulty(answers, weak, difficulty):
    now = datetime(2034, 5, 9, 13, tzinfo=timezone.utc)
    plan, _ = fixture(now, answers)
    evidence = assessment(plan, now)
    assert evidence[0]["weak"] is weak
    assert recommended_difficulty(plan, evidence) == difficulty
    plan["config"]["difficulty_locked"] = True
    assert recommended_difficulty(plan, evidence) == "Medium"


def test_paused_unanswered_material_is_not_learning_failure():
    now = datetime(2033, 1, 2, 12, tzinfo=timezone.utc)
    plan, session = fixture(now, [0, 1])
    plan["status"] = "paused"
    plan["progress"] = {session["id"]: {"delivery_status": "paused"}}
    assert assessment(plan, now) == []
    assert event(plan, session, now)["status"] == "paused"
    result = daily_statistics([plan], now.date(), timezone.utc, now, lambda p, s, t: event(p, s, t)["status"])
    assert result["scheduled"] == result["missed"] == result["incorrect"] == 0


def test_daily_progress_uses_actual_attempt_date_and_reschedule_slots_are_future():
    now = datetime(2033, 1, 2, 12, tzinfo=timezone.utc)
    plan, session = fixture(now, [0, 1])
    result = daily_statistics([plan], now.date(), timezone.utc, now, lambda p, s, t: event(p, s, t)["status"])
    assert result["completed"] == 1 and result["quiz_accuracy"] == 50
    plan["progress"] = {}
    options = reschedule_options(plan, session, now)
    assert options and all(item > now and item.date() <= now.date() + timedelta(days=1) for item in options)
    assert len(options) == len(set(options))


@pytest.mark.parametrize("invalid", [{"daily_limit": 0}, {"daily_limit": 2.5}, {"quiet_enabled": True, "quiet_start": 600, "quiet_end": 600}])
def test_preferences_reject_invalid_values(invalid):
    with pytest.raises(ValidationError):
        StudyDeliveryPreferences(**invalid)


def test_shared_capacity_rotates_toward_the_under_served_plan():
    now = datetime(2034, 5, 9, 13, tzinfo=timezone.utc)
    first, a = fixture(now, [])
    second, b = fixture(now, [])
    first["progress"] = second["progress"] = {}
    a["at"] = now.isoformat()
    b["at"] = (now + timedelta(hours=1)).isoformat()
    preferences = StudyDeliveryPreferences(daily_limit=1).model_dump()
    yesterday = now - timedelta(days=1)
    records = {("previous", "previous", yesterday): {"plan_id": first["id"], "state": "presented", "attempted_at": yesterday.isoformat()}}
    assert should_yield_daily_capacity(first["id"], [first, second], records, preferences, now, timezone.utc)
    assert not should_yield_daily_capacity(second["id"], [first, second], records, preferences, now, timezone.utc)
