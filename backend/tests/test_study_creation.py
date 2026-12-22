import json
from collections import OrderedDict
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timedelta, timezone
from threading import Barrier, Event
from types import SimpleNamespace
from uuid import uuid4, uuid5

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient

from app.api.v1.endpoints import study_plans
from app.core.config import settings
from app.main import app
from app.schemas.study_plan import CreateStudyPlan, StudyConfig
from app.services import study_creation_jobs as jobs, study_material as material


def test_review_prepares_verified_first_items_without_creating_a_plan(monkeypatch):
    clock = datetime(2032, 5, 4, 10, 58, tzinfo=timezone.utc)
    owner, other = str(uuid4()), str(uuid4())
    sections = material.sections_from_text(
        "Definition: Refraction is the bending of light when it crosses between materials."
    )
    draft = CreateStudyPlan(
        id=uuid4(), source_id=uuid4(), content_type="keyPoints",
        start_date=clock.date(), end_date=clock.date(), weekdays=[clock.isoweekday()], timezone="UTC",
        window_start=659, window_end=666, interval=3, frequency=3, reminders=True,
        topics=[section["id"] for section in sections], key_point_count=1,
    )
    monkeypatch.setattr(study_plans, "utc_now", lambda: clock)
    monkeypatch.setattr(study_plans, "_first_item_drafts", OrderedDict())
    monkeypatch.setattr(study_plans, "row", lambda table, user, key:
                        {"sections": sections} if table == "study_sources" and user == owner and key == draft.source_id else None)
    assert study_plans.prepare_creation(draft, owner).status_code == 204
    assert set(study_plans._first_item_drafts) == {(owner, draft.id)}
    _, _, items = study_plans._first_item_drafts[(owner, draft.id)]
    assert items[0]["generation_method"] == "source_extract"
    assert items[0]["point"] in sections[0]["text"] and items[0]["learning_units"]
    with pytest.raises(HTTPException) as error:
        study_plans.prepare_creation(draft, other)
    assert error.value.status_code == 404


def test_first_session_can_publish_while_the_first_source_section_is_slow(monkeypatch):
    first_published = Event()
    sections = [
        {"id": "waves", "label": "Waves", "text": "Definition: Frequency is the number of oscillations per unit of time."},
        {"id": "light", "label": "Light", "text": "Definition: Refraction is the bending of light when it crosses between materials."},
    ]
    instant = datetime(2032, 5, 4, 10, tzinfo=timezone.utc)
    config = StudyConfig(
        source_id=uuid4(), content_type="keyPoints", weekdays=[2],
        start_date=instant.date(), end_date=instant.date(), timezone="UTC",
        window_start=600, window_end=660, interval=30, frequency=2, reminders=True,
        topics=["waves", "light"], key_point_count=1,
    )

    def generate(mode, quantity, selected, *_args, **_kwargs):
        section = selected[0]
        if section["id"] == "waves":
            assert first_published.wait(2), "Fast sections must publish without waiting for slower sections"
        return [{"point": section["text"], "reference": section["label"], "evidence": section["text"]}]

    early = []

    def publish(session):
        early.append(session)
        first_published.set()

    monkeypatch.setattr(material, "generate_items", generate)
    slots = [(instant + timedelta(minutes=30 * index), "keyPoints") for index in range(2)]
    sessions = material.build_sessions(uuid4(), config, sections, slots, on_first_ready=publish)
    assert early == [sessions[0]]
    assert [session["items"][0]["reference"] for session in sessions] == ["Light", "Waves"]


def test_short_summary_recovers_a_plan_with_an_already_published_partial_portion():
    start = datetime(2032, 5, 4, 10, tzinfo=timezone.utc)
    material_text = (
        "Definition: Voltage is the electrical potential difference measured between two points.\n"
        "Definition: Resistance is the opposition to current flowing through a conductor.\n"
        "Definition: Capacitance is the ability to store separated electric charge.\n"
        "Definition: Electric power is the rate of electrical energy transfer."
    )
    units = material.inventory([{"id": "circuits", "label": "Circuits", "text": material_text}])
    settings = SimpleNamespace(summary_length="Short")
    fixed = {"id": "first", "at": start.isoformat(), "items": [{"paragraphs": [units[0].evidence]}]}
    unfinished = {"id": "second", "at": (start + timedelta(days=1)).isoformat(),
                  "items": [{"id": "second-item", "paragraphs": [units[1].evidence]}]}
    result = material.rebalance_summary_portions([fixed, unfinished], {"first": fixed}, units, settings)
    assert result[0] == fixed
    assert result[1]["at"] == unfinished["at"]
    assert result[1]["items"][0]["id"] == "second-item"
    assert result[1]["items"][0]["paragraphs"] == [unit.evidence for unit in units[1:]]


def test_legacy_queue_recovery_is_specific_and_runs_once(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "jobs.sqlite3")
    for key, mode, message in (
        ("verification", "keyPoints", material.VERIFICATION_ERROR),
        ("assignment", "summary", material.LEGACY_ASSIGNMENT_ERROR),
        ("capacity", "quiz", "Select more material."),
    ):
        jobs.enqueue("owner", key, {"content_type": mode}, {}, lambda value: value)
        job = jobs.claim("owner", key)
        assert jobs.set_stage(job, "failed", error=message, error_code=422)
    recover = lambda: jobs.recover_legacy_verification_failures(
        material.VERIFICATION_ERROR, material.LEGACY_ASSIGNMENT_ERROR,
    )
    assert recover() == 2
    assert recover() == 0
    assert jobs.get("owner", "capacity")["stage"] == "failed"
    assert jobs.get("owner", "assignment")["stage"] == "pending"


@pytest.mark.parametrize("mode", ["quiz", "flashcards", "summary", "keyPoints"])
@pytest.mark.parametrize("failure_code", [None, 429, 504])
def test_25_sessions_recover_from_verification_rejections(monkeypatch, mode, failure_code):
    facts = (
        "Definition: Voltage is the electrical potential difference measured between two points.",
        "Definition: Resistance is the opposition to current flowing through a conductor.",
        "Definition: Capacitance is the ability to store separated electric charge.",
        "Definition: Electric power is the rate of electrical energy transfer.",
    )
    sections = material.sections_from_text("\n".join(
        f"Slide {i}: Circuit principles\n{fact}" for i, fact in enumerate(facts, 1)
    ))
    start = datetime(2032, 5, 4, 10, tzinfo=timezone.utc)
    config = StudyConfig(
        source_id=uuid4(), content_type=mode, weekdays=list(range(1, 8)),
        start_date=start.date(), end_date=(start + timedelta(days=24)).date(),
        timezone="UTC", window_start=540, window_end=600, interval=30,
        frequency=1, reminders=True, topics=[section["id"] for section in sections],
        quiz_count=3, flashcard_count=3, key_point_count=3,
    )
    def generate(**_):
        if failure_code:
            error = RuntimeError("provider failed")
            error.code = failure_code
            raise error
        return SimpleNamespace(text='{"items": []}')

    client = SimpleNamespace(models=SimpleNamespace(generate_content=generate))
    monkeypatch.setattr(material.summarizer_service, "_get_client", lambda: client)
    slots = [(start + timedelta(days=i), mode) for i in range(25)]
    sessions = material.build_sessions(uuid4(), config, sections, slots)
    assert len(sessions) == 25
    assert all(len(s["items"]) == config.quantity(mode) for s in sessions)
    assert all(len({material.item_fingerprint(mode, item) for item in session["items"]})
               == config.quantity(mode) for session in sessions)
    assert all(item["evidence"] in facts for session in sessions for item in session["items"])
    assert {unit.id for unit in material.inventory(sections)} <= {
        unit for session in sessions for item in session["items"] for unit in item["learning_units"]
    }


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
    # The repeated placeholder text is for assignment behavior, not capacity estimation.
    monkeypatch.setattr(material, "distinct_item_limit", lambda *args: max(quantity, 40))
    monkeypatch.setattr(material, "source_item_limits", lambda parts: {section["id"]: 40 for section in parts})
    monkeypatch.setattr(material, "workload_floor", lambda parts, *_: {
        section["id"]: 40 if mode == "flashcards" else 1 for section in parts
    })
    early = []
    sessions = material.build_sessions(uuid4(), config, sections, slots, on_first_ready=early.append)
    assert early == sessions[:1]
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


def test_one_mcq_rejects_an_unsupported_correct_choice(monkeypatch):
    quote = "Electrical current is the flow of charge through a conductor."
    config = SimpleNamespace(quiz_type="Single-Answer Multiple Choice", quiz_difficulty="Medium",
                             quiz_session_policy="single_mcq")
    options = ["Flow of charge", "Light intensity", "Temperature"]
    item = {"question": "What is electrical current?", "options": options, "correct": [1],
            "topic": "Current", "difficulty": "Medium", "evidence": quote,
            "explanation": "It measures light intensity."}
    calls = []

    def generate(**_):
        calls.append(1)
        return SimpleNamespace(text=json.dumps({"items": [item if len(calls) == 1 else {**item, "correct": [0]}]}))

    monkeypatch.setattr(material.summarizer_service, "_get_client",
                        lambda: SimpleNamespace(models=SimpleNamespace(generate_content=generate)))
    result = material.generate_items("quiz", 1, [{"text": quote, "label": "Circuits"}], config,
                                     [], models=["unsupported-answer-test", "supported-answer-test"])
    assert len(calls) == 2
    assert len(result[0]["options"]) == 3
    assert result[0]["options"][result[0]["correct"][0]] == "Flow of charge"
    assert result[0]["explanation"] == quote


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


def test_transient_failure_requeues_once_without_losing_checkpoint(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "jobs.sqlite3")
    clock = [200000.0]
    monkeypatch.setattr(jobs, "time", lambda: clock[0])
    jobs.enqueue("owner", "id", {}, {}, lambda value: value)
    first = jobs.claim("owner", "id")
    assert jobs.set_stage(first, "saving", sessions=[{"checkpoint": True}])
    assert jobs.defer_retry(first)
    assert not jobs.runnable()
    clock[0] += 4
    assert jobs.runnable() == [("owner", "id")]
    second = jobs.claim("owner", "id")
    assert json.loads(second["sessions"]) == [{"checkpoint": True}]
    assert not jobs.defer_retry(second)


@pytest.mark.parametrize("failure", [False, True])
def test_creation_persists_before_generation_and_recovers(tmp_path, monkeypatch, failure):
    monkeypatch.setattr(settings, "STUDY_CREATION_DB_PATH", tmp_path / "jobs.sqlite3")
    owner, plan_id, source_id = map(str, (uuid4(), uuid4(), uuid4()))
    identity = [owner]
    clock = [datetime(2032, 5, 3, tzinfo=timezone.utc)]
    stored = {}
    generated = []
    writes = []
    fail_next = [failure]
    initial_reads = Barrier(2)
    monkeypatch.setattr(study_plans, "utc_now", lambda: clock[0])
    app.dependency_overrides[study_plans.owner] = lambda: identity[0]

    def row(table, user, key):
        if user == owner and not writes:
            initial_reads.wait(2)
        if user == owner and table == "study_sources" and str(key) == source_id:
            return {"id": source_id, "title": "Study notes", "sections": []}
        return stored.get((user, str(key)))

    def build(plan_id, config, sections, slots, *, on_organizing, on_first_ready, first_session, **kwargs):
        assert jobs.get(owner, str(plan_id))["stage"] == "preparing"
        generated.append(len(slots))
        prepared = [{"id": str(uuid5(plan_id, f"{instant.isoformat()}/{mode}")), "at": instant.isoformat(),
                     "mode": mode, "preview": "Study notes", "items": [{"id": "existing-item"}]}
                    for instant, mode in slots]
        if first_session is None:
            assert stored[owner, str(plan_id)]["sessions"][0]["items"] == []
            on_first_ready(prepared[0])
        else:
            assert first_session == prepared[0]
        assert stored[owner, str(plan_id)]["sessions"][0]["items"]
        assert not stored[owner, str(plan_id)]["sessions"][1]["items"]
        on_organizing()
        if fail_next[0]:
            fail_next[0] = False
            raise RuntimeError("Test interrupted the first attempt.")
        clock[0] = slots[-1][0] + timedelta(seconds=1)
        return prepared

    def insert(table, record):
        writes.append(record["id"])
        value = {**record, "status": "active", "progress": {}, "revision": 0}
        stored[owner, plan_id] = value
        return [value]

    def update(current, changes):
        current.update(changes)
        return current

    monkeypatch.setattr(study_plans, "row", row)
    monkeypatch.setattr(study_plans, "validate_learning_capacity", lambda *args: None)
    monkeypatch.setattr(study_plans, "build_sessions", build)
    monkeypatch.setattr(study_plans, "insert", insert)
    monkeypatch.setattr(study_plans, "update", update)
    body = {
        "id": plan_id, "source_id": source_id, "content_type": "flashcards", "weekdays": [1, 2, 3, 4, 5, 6, 7],
        "start_date": str(date(2032, 5, 4)), "end_date": str(date(2032, 5, 4)), "timezone": "UTC",
        "window_start": 540, "window_end": 720, "interval": 30, "frequency": 2,
        "reminders": True, "topics": ["section-1"],
    }
    root = "/api/v1/study-plans"
    url = f"{root}/creation-jobs"
    try:
        with TestClient(app) as client:
            created = client.post(url, json=body)
            assert created.status_code == 202
            event, later = created.json()["events"]
            assert event["content_state"] == "preparing" and not event["reminders"]
            assert not generated and writes == [plan_id]
            assert client.get(f"{root}/{plan_id}/sessions/{event['id']}").status_code == 409
            assert client.post(url, json=body).status_code == 202
            assert writes == [plan_id] and jobs.runnable() == [(owner, plan_id)]
        # No browser request or status poll is needed for workers to claim the job.
        study_plans.run_creation_job(owner, plan_id)
        with TestClient(app) as client:
            if failure:
                assert client.get(f"{url}/{plan_id}").json()["stage"] == "failed"
                assert [bool(item["items"]) for item in stored[owner, plan_id]["sessions"]] == [True, False]
                assert client.post(f"{root}/{plan_id}/retry-preparation").status_code == 202
                study_plans.run_creation_job(owner, plan_id)
            completed = client.get(f"{url}/{plan_id}").json()
            ready, ready_later = completed["events"]
            assert completed["stage"] == "completed" and ready["id"] == event["id"]
            assert ready_later["id"] == later["id"] and ready_later["content_state"] == "ready" and not ready_later["reminders"]
            assert client.post(url, json=body | {"frequency": 3}).status_code == 409
            assert generated == ([2, 2] if failure else [2]) and writes == [plan_id]
            identity[0] = str(uuid4())
            assert client.get(f"{url}/{plan_id}").status_code == 404
    finally:
        app.dependency_overrides.pop(study_plans.owner, None)
