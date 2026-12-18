import json
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timedelta, timezone
from types import SimpleNamespace
from uuid import uuid4

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient

from app.api.v1.endpoints import study_plans
from app.core.config import settings
from app.main import app
from app.schemas.study_plan import StudyConfig
from app.services import study_creation_jobs as jobs, study_material as material


@pytest.mark.parametrize(
    "mode,quantity,days,section_count,words",
    [
        ("summary", 1, 5, 1, 110),
        ("quiz", 5, 10, 3, 350),
        ("flashcards", 20, 21, 1, 1800),
        ("keyPoints", 8, 20, 12, 470),
    ],
)
def test_unique_banks_keep_full_review_workload(monkeypatch, mode, quantity, days, section_count, words):
    start = datetime(2032, 5, 4, 10, tzinfo=timezone.utc)
    sections = [{"id": str(i), "label": str(i), "text": "topic " * words} for i in range(section_count)]
    config = StudyConfig(
        source_id=uuid4(), content_type=mode, weekdays=[1, 2, 3, 4, 5, 6, 7],
        start_date=start.date(), end_date=(start + timedelta(days=days-1)).date(),
        timezone="UTC", window_start=480, window_end=600, interval=30, frequency=1,
        reminders=True, topics=[item["id"] for item in sections],
        quiz_count=quantity, flashcard_count=quantity, key_point_count=quantity,
    )
    field = material._item_fields[mode]
    slots = [(start + timedelta(days=i), mode) for i in range(days)]
    batches = []

    def generate(mode, size, source, config, seen, **kwargs):
        label = source[0]["label"]
        result = [{field: f"{label} fact {len(seen) + i}", "reference": label} for i in range(size)]
        seen.extend(item[field] for item in result)
        batches.append(size)
        return result

    monkeypatch.setattr(material, "generate_items", generate)
    sessions = material.build_sessions(uuid4(), config, sections, slots)
    assert len(sessions) == days
    assert all(s["mode"] == mode and len(s["items"]) == quantity for s in sessions)
    assert len({item["id"] for session in sessions for item in session["items"]}) == days * quantity
    assert {item["reference"] for session in sessions for item in session["items"]} == set(config.topics)
    assert all(len({item[field] for item in session["items"]}) == quantity for session in sessions)
    assert all(1 <= size <= 8 for size in batches)
    assert sum(batches) < days * quantity
    if mode == "flashcards":
        assert len(batches) == 5
        assert len({item[field] for session in sessions[:2] for item in session["items"]}) == 40
        batches.clear()
        material.build_sessions(uuid4(), config, sections, slots, previous_sessions=sessions)
        assert not batches


@pytest.mark.parametrize("code", [429, 504])
def test_model_failures_use_bounded_attempts(monkeypatch, code):
    options = []

    def request(**kwargs):
        options.append(kwargs["config"].http_options)
        error = RuntimeError("upstream private detail")
        error.code = code
        raise error

    fake = SimpleNamespace(models=SimpleNamespace(generate_content=request))
    monkeypatch.setattr(material.summarizer_service, "_get_client", lambda: fake)
    with pytest.raises(HTTPException) as error:
        material.generate_items("keyPoints", 2, [{"text": "source", "label": "topic"}], None, [])
    assert error.value.status_code == (429 if code == 429 else 503)
    assert "private" not in error.value.detail
    assert len(options) <= (4 if code == 504 else 3)
    assert all(option.timeout <= 15000 and option.retry_options.attempts == 1 for option in options)


def test_saved_compatible_quiz_can_fill_rescheduled_slots_without_gemini(monkeypatch):
    start = datetime(2032, 5, 4, 10, tzinfo=timezone.utc)
    config = StudyConfig(
        source_id=uuid4(), content_type="quiz", weekdays=[2],
        start_date=start.date(), end_date=start.date(), timezone="UTC", window_start=600,
        window_end=620, interval=5, frequency=3, reminders=True, topics=["eclipse"], quiz_count=1,
    )
    section = {"id": "eclipse", "label": "Eclipse", "text": "eclipse " * 300}
    saved = {"mode": "quiz", "items": [{"question": "What is an eclipse?", "reference": "Eclipse"}]}
    def forbidden(*args, **kwargs):
        pytest.fail("The verified saved question already meets the per-session quantity.")
    monkeypatch.setattr(material, "generate_items", forbidden)
    slots = [(start + timedelta(minutes=i * 5), "quiz") for i in range(3)]
    sessions = material.build_sessions(uuid4(), config, [section], slots, previous_sessions=[saved])
    assert len({session["id"] for session in sessions}) == 3
    assert all(session["items"][0]["question"] == saved["items"][0]["question"] for session in sessions)


def test_generation_retries_one_transport_error_on_the_same_model(monkeypatch):
    from httpx import RemoteProtocolError

    quote = "The central shadow of a solar eclipse is called the umbra."
    calls = []

    def request(**kwargs):
        calls.append(kwargs["model"])
        if len(calls) == 1:
            raise RemoteProtocolError("test disconnect")
        return SimpleNamespace(text=json.dumps({"items": [
            {"topic": "Eclipse", "evidence": quote, "point": quote},
        ]}))

    fake = SimpleNamespace(models=SimpleNamespace(generate_content=request))
    monkeypatch.setattr(material.summarizer_service, "_get_client", lambda: fake)
    result = material.generate_items("keyPoints", 1, [{"text": quote, "label": "Eclipse"}], None, [],
                                     models=["primary", "secondary"])
    assert calls == ["primary", "primary"]
    assert result[0]["evidence"] == quote


def test_fallback_only_requests_missing_verified_items(monkeypatch):
    quote = "The central shadow of a solar eclipse is called the umbra."
    calls = []

    def request(**kwargs):
        calls.append(json.loads(kwargs["contents"]))
        valid = {"topic": "Eclipse", "evidence": quote, "point": f"Grounded point {len(calls)}"}
        items = [valid, dict(valid, evidence="Made up quote unrelated to the study source.")]
        return SimpleNamespace(text=json.dumps({"items": items}))

    monkeypatch.setattr(material.summarizer_service, "_get_client",
                        lambda: SimpleNamespace(models=SimpleNamespace(generate_content=request)))
    seen = []
    items = material.generate_items("keyPoints", 2, [{"text": quote, "label": "Eclipse"}], None, seen)
    assert [item["evidence"] for item in items] == [quote, quote]
    assert [call["requested_items"] for call in calls] == [2, 1]
    assert calls[1]["avoid_repeating"] == [seen[0]]


def test_job_claim_is_exclusive_and_survives_reopening(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "jobs.sqlite3")
    clock = [200000.0]
    monkeypatch.setattr(jobs, "time", lambda: clock[0])
    jobs.enqueue("owner", "id", {}, {}, lambda v: v)
    with ThreadPoolExecutor(max_workers=5) as pool:
        claims = list(pool.map(lambda _: jobs.claim("owner", "id"), range(5)))
    first, = [job for job in claims if job is not None]
    assert jobs.set_stage(first, "saving", sessions=[{"checkpoint": True}])
    assert jobs.get("other", "id") is None
    clock[0] += jobs.LEASE_SECONDS + 1
    second = jobs.claim("owner", "id")
    assert second["attempts"] == 2 and "checkpoint" in second["sessions"]
    assert not jobs.set_stage(first, "completed")
    clock[0] += jobs.LEASE_SECONDS + 1
    assert jobs.claim("owner", "id") is None
    assert jobs.get("owner", "id")["stage"] == "failed"


@pytest.mark.parametrize("failure", ["storage", "expired"])
def test_creation_job_reports_real_stages_and_retries_without_regeneration(tmp_path, monkeypatch, failure):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "jobs.sqlite3")
    owner, plan_id, source_id = map(str, (uuid4(), uuid4(), uuid4()))
    identity = [owner]
    clock = [datetime(2032, 5, 3, tzinfo=timezone.utc)]
    stored = {}
    generated = []
    writes = []
    monkeypatch.setattr(study_plans, "utc_now", lambda: clock[0])
    app.dependency_overrides[study_plans.owner] = lambda: identity[0]

    def row(table, user, key):
        if user == owner and table == "study_sources" and str(key) == source_id:
            return {"id": source_id, "title": "Study notes", "sections": []}
        return stored.get((user, str(key)))

    def build(plan_id, config, sections, slots, *, on_organizing, **kwargs):
        assert jobs.get(owner, str(plan_id))["stage"] == "preparing"
        generated.append(len(slots))
        on_organizing()
        assert jobs.get(owner, str(plan_id))["stage"] == "organizing"
        if failure == "expired":
            clock[0] = slots[0][0]
        return [{"id": str(uuid4()), "at": instant.isoformat(), "mode": mode,
                 "preview": "Study notes", "items": [{"id": "existing-item"}]} for instant, mode in slots]

    def insert(table, record):
        job = jobs.get(owner, str(plan_id))
        assert job["stage"] == "saving" and "existing-item" in job["sessions"]
        writes.append(record["id"])
        if failure == "storage" and len(writes) == 1:
            raise HTTPException(503, study_plans.STORAGE_ERROR)
        value = {**record, "status": "active", "progress": {}}
        stored[owner, plan_id] = value
        return [value]

    monkeypatch.setattr(study_plans, "row", row)
    monkeypatch.setattr(study_plans, "build_sessions", build)
    monkeypatch.setattr(study_plans, "insert", insert)
    body = {
        "id": plan_id, "source_id": source_id, "content_type": "flashcards", "weekdays": [1, 2, 3, 4, 5, 6, 7],
        "start_date": str(date(2032, 5, 4)), "end_date": str(date(2032, 5, 4)), "timezone": "UTC",
        "window_start": 540, "window_end": 720, "interval": 30, "frequency": 1,
        "reminders": True, "topics": ["section-1"],
    }
    url = "/api/v1/study-plans/creation-jobs"
    try:
        with TestClient(app) as client:
            assert client.post(url, json=body).json() == {"stage": "pending"}
            failed = client.get(f"{url}/{plan_id}")
            assert failed.json()["stage"] == "failed"
            if failure == "expired":
                assert failed.json()["error_code"] == 409
                assert not writes
                body |= {"start_date": "2032-05-05", "end_date": "2032-05-05"}
            else:
                assert failed.json()["error"] == study_plans.STORAGE_ERROR
                assert failed.json()["error_code"] == 503
            assert not stored
            assert client.post(url, json=body).status_code == 202
            completed = client.get(f"{url}/{plan_id}")
            assert completed.json()["stage"] == "completed"
            assert len(completed.json()["events"]) == 1
            assert client.post(url, json=body).json() == completed.json()
            assert client.post(url, json=body | {"frequency": 2}).status_code == 409
            assert generated == [1] and len(stored) == 1
            assert writes == ([plan_id, plan_id] if failure == "storage" else [plan_id])
            identity[0] = str(uuid4())
            assert client.get(f"{url}/{plan_id}").status_code == 404
    finally:
        app.dependency_overrides.pop(study_plans.owner, None)
