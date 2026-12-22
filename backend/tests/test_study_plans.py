import json
from datetime import date, datetime, time, timedelta, timezone
from types import SimpleNamespace
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
from postgrest.exceptions import APIError

from app.api.v1.endpoints import study_plans
from app.main import app
from app.schemas.study_plan import StudyConfig
from app.services import study_material


now = datetime(2026, 11, 30, tzinfo=timezone.utc)
source = (
    "The Moon passes between Earth and the Sun during a solar eclipse. "
    "The central shadow is called the umbra. Observers in the penumbra see a partial eclipse. "
    "Eclipses depend on the orbital alignment of the Sun, Earth and Moon."
)
quote = "The central shadow is called the umbra."


@pytest.mark.parametrize("failure, log_code", [
    (None, None),
    (APIError({"message": "PRIVATE SQL DETAIL", "code": "PGRST205"}), "PGRST205"),
    (ConnectionError("PRIVATE CONNECTION DETAIL"), "-"),
])
def test_calendar_distinguishes_empty_result_from_storage_failure(monkeypatch, caplog, failure, log_code):
    user_id = str(uuid4())

    class Query:
        def select(self, fields):
            assert fields == "*"
            return self

        def eq(self, field, value):
            assert (field, value) == ("user_id", user_id)
            return self

        def neq(self, field, value):
            assert (field, value) == ("status", "deleted")
            return self

        def execute(self):
            if failure is not None:
                raise failure
            return SimpleNamespace(data=[])

    def table(name):
        assert name == "study_plans"
        return Query()

    monkeypatch.setattr(study_plans, "get_supabase_admin_client", lambda: SimpleNamespace(table=table))
    app.dependency_overrides[study_plans.owner] = lambda: user_id
    try:
        response = TestClient(app).get("/api/v1/study-plans/events")
        if failure is None:
            assert response.status_code == 200
            assert response.json() == []
        else:
            assert response.status_code == 503
            assert response.json() == {"detail": study_plans.STORAGE_ERROR}
            assert f"operation=select table=study_plans error_type={type(failure).__name__} code={log_code}" in caplog.text
            assert "PRIVATE" not in caplog.text
            assert "PRIVATE" not in response.text
    finally:
        app.dependency_overrides.pop(study_plans.owner, None)


@pytest.mark.parametrize("owner_row_exists, expected_status", [(True, 200), (False, 409)])
def test_upload_race_requires_a_persisted_owner_source(monkeypatch, owner_row_exists, expected_status):
    user_id = str(uuid4())
    selected = None

    def row(table, owner, record_id):
        assert table == "study_sources"
        assert owner == user_id
        return selected if owner_row_exists else None

    def insert(table, payload):
        nonlocal selected
        assert payload["user_id"] == user_id
        if table == "documents":
            assert quote in payload["extracted_text"]
            return [payload]
        assert table == "study_sources"
        assert quote in payload["sections"][0]["text"]
        # A concurrent upload may already have stored this exact source.
        selected = payload
        return []

    monkeypatch.setattr(study_plans, "row", row)
    monkeypatch.setattr(study_plans, "insert", insert)
    app.dependency_overrides[study_plans.owner] = lambda: user_id
    try:
        with TestClient(app) as client:
            response = client.post(
                "/api/v1/study-plans/sources",
                files={"file": ("eclipse.txt", source.encode(), "text/plain")},
            )
            assert response.status_code == expected_status
            if owner_row_exists:
                assert response.json()["id"] == selected["id"]
                assert client.get(f"/api/v1/study-plans/sources/{selected['id']}").json() == response.json()
    finally:
        app.dependency_overrides.pop(study_plans.owner, None)


def config(**values):
    return StudyConfig(
        **({"source_id": uuid4(), "content_type": "quiz", "weekdays": [1, 3, 5],
            "start_date": date(2026, 11, 30), "end_date": date(2026, 12, 13),
            "timezone": "Asia/Karachi", "window_start": 540, "window_end": 720,
            "interval": 30, "frequency": 3, "reminders": True,
            "topics": ["section-1"], "quiz_count": 3} | values)
    )


def test_two_weeks_monday_wednesday_friday():
    plan = config()
    slots = study_material.schedule(plan, now)
    assert len(slots) == 18
    assert sum(plan.quantity(mode) for _, mode in slots) == 54
    assert {instant.isoweekday() for instant, _ in slots} == {1, 3, 5}
    assert len(set(instant.date() for instant, _ in slots)) == 6
    assert [instant.hour for instant, _ in slots[:3]] == [4, 5, 6]
    assert [instant.hour for instant, _ in slots[3:6]] == [5, 6, 7]


@pytest.mark.parametrize("mode", ["quiz", "flashcards", "summary", "keyPoints"])
def test_plan_schedules_only_its_selected_content_type(mode):
    slots = study_material.schedule(config(content_type=mode), now)
    assert len(slots) == 18
    assert {scheduled_mode for _, scheduled_mode in slots} == {mode}


@pytest.mark.parametrize("mode", ["quiz", "flashcards", "summary", "keyPoints"])
def test_next_minute_and_short_intervals_for_each_format(mode):
    zone = ZoneInfo("Asia/Kathmandu")
    clock = datetime(2032, 5, 4, 10, 58, 41, tzinfo=zone)
    plan = config(start_date=clock.date(), end_date=clock.date(), weekdays=[clock.isoweekday()],
                  timezone="Asia/Kathmandu", window_start=659, window_end=666,
                  interval=3, frequency=3, content_type=mode)
    slots = study_material.schedule(plan, clock)
    assert [(instant.astimezone(zone).strftime("%H:%M"), kind) for instant, kind in slots] == [
        ("10:59", mode), ("11:02", mode), ("11:05", mode),
    ]
    timestamps = [int(instant.timestamp() * 1000) for instant, _ in slots]
    assert len(study_material.schedule(plan.model_copy(update={"interval": 1, "frequency": 8}), clock)) == 8
    later = clock.replace(hour=11, minute=4, second=20)
    assert [instant.astimezone(zone).minute for instant, _ in study_material.schedule(plan, later)] == [5]
    with pytest.raises(HTTPException, match="Review and confirm"):
        study_material.schedule(plan.model_copy(update={"confirmed_slots": timestamps}), later, require_confirmation=True)


@pytest.mark.parametrize("invalid", [
    {"content_type": None},
    {"content_type": "unknown"},
    {"content_type": ["quiz", "flashcards"]},
    {"modes": ["quiz", "flashcards"]},
])
def test_api_rejects_invalid_or_multiple_types(invalid):
    app.dependency_overrides[study_plans.owner] = lambda: str(uuid4())
    try:
        request = config().model_dump(mode="json") | {"id": str(uuid4())} | invalid
        response = TestClient(app).post("/api/v1/study-plans", json=request)
        assert response.status_code == 422
    finally:
        app.dependency_overrides.pop(study_plans.owner, None)


def test_expired_and_impossible_schedules_rejected():
    with pytest.raises(HTTPException, match="End time must be after start time"):
        study_material.schedule(config(window_start=720, window_end=720), now)
    with pytest.raises(HTTPException, match="future sessions"):
        study_material.schedule(config(), datetime(2027, 1, 1, tzinfo=timezone.utc))


def test_same_day_cutoff_tomorrow_and_device_clock():
    local_now = datetime(2026, 11, 30, 12, 25, tzinfo=timezone.utc)  # 17:25 in the test zone
    plan = config(end_date=date(2026, 11, 30), timezone="Asia/Karachi",
                  window_start=1051, window_end=1081, frequency=3, interval=10)
    assert len(study_material.schedule(plan, local_now)) == 3
    for elapsed_start in (1040, 1044, 1045):
        remaining = study_material.schedule(plan.model_copy(update={"window_start": elapsed_start}), local_now)
        assert len(remaining) == 3 and remaining[0][0] == local_now + timedelta(minutes=1)
    tomorrow = plan.model_copy(update={
        "start_date": date(2026, 12, 1), "end_date": date(2026, 12, 1),
        "weekdays": [2], "window_start": 60, "window_end": 120,
    })
    assert len(study_material.schedule(tomorrow, local_now)) == 3
    with pytest.raises(HTTPException, match="device clock"):
        study_material.schedule(tomorrow.model_copy(update={"device_time": now}), local_now)


def test_recurring_window_skips_elapsed_today_and_preserves_later_days():
    local_now = datetime(2026, 11, 30, 6, 0, tzinfo=timezone.utc)
    slots = study_material.schedule(config(end_date=date(2026, 12, 2)), local_now)
    assert [instant.hour for instant, _ in slots] == [6, 6, 5, 6, 7]
    assert [instant.day for instant, _ in slots] == [30, 30, 2, 2, 2]
    shifted = config(timezone="UTC-04:00", end_date=date(2026, 12, 2))
    assert study_material.schedule(shifted, local_now)[0][0].hour == 13


@pytest.mark.parametrize("zone_name,start,days,frequency,selected_offsets", [
    ("Pacific/Kiritimati", date(2027, 1, 1), 1, 1, {0}),
    ("Asia/Kathmandu", date(2028, 2, 29), 4, 3, {0, 2}),
    ("America/Los_Angeles", date(2027, 3, 13), 3, 2, {0, 1, 2}),
    ("Europe/Berlin", date(2027, 10, 30), 3, 4, {1, 2}),
    ("America/St_Johns", date(2030, 12, 30), 7, 2, {0, 3, 6}),
])
def test_calendar_period_respects_local_dates_weekdays_and_quantity(
    zone_name, start, days, frequency, selected_offsets,
):
    zone = ZoneInfo(zone_name)
    requested_days = {start + timedelta(days=offset) for offset in selected_offsets}
    before_start = datetime.combine(start - timedelta(days=1), time(22), zone)
    plan = config(
        start_date=start, end_date=start + timedelta(days=days - 1), timezone=zone_name,
        weekdays=sorted({day.isoweekday() for day in requested_days}),
        window_start=20 * 60, window_end=23 * 60 + 59, frequency=frequency,
        content_type="keyPoints", key_point_count=7,
    )
    slots = study_material.schedule(plan, before_start.astimezone(timezone.utc))
    assert len(slots) == len(requested_days) * frequency
    assert sum(plan.quantity(mode) for _, mode in slots) == len(slots) * 7
    assert all(instant.tzinfo == timezone.utc for instant, _ in slots)
    assert {instant.astimezone(zone).date() for instant, _ in slots} == requested_days
    assert len({instant for instant, _ in slots}) == len(slots)
    for instant, _ in slots:
        local = instant.astimezone(zone)
        expiry = study_material.reminder_expiration(instant, zone).astimezone(zone)
        assert time(20) < local.time() <= time(23, 59)
        assert expiry.date() == local.date() + timedelta(days=1)
        assert expiry.time() == time.min


@pytest.mark.parametrize("zone_name,local_day,from_minute,to_minute,frequency,valid", [
    ("UTC", date(2028, 2, 29), 1416, 1439, 2, True),
    ("Asia/Kathmandu", date(2029, 6, 1), 1416, 1439, 4, False),
    ("Pacific/Auckland", date(2030, 12, 31), 1405, 1409, 1, False),
    ("America/Los_Angeles", date(2032, 9, 20), 1429, 1439, 1, True),
])
def test_same_day_cutoff_and_remaining_time(zone_name, local_day, from_minute, to_minute, frequency, valid):
    zone = ZoneInfo(zone_name)
    local_now = datetime.combine(local_day, time(23, 30), zone)
    plan = config(
        start_date=local_day, end_date=local_day, timezone=zone_name,
        weekdays=[local_day.isoweekday()], window_start=from_minute,
        window_end=to_minute, frequency=frequency, interval=10,
    )
    if valid:
        slots = study_material.schedule(plan, local_now.astimezone(timezone.utc))
        assert len(slots) == frequency
        assert all(instant.astimezone(zone).date() == local_day for instant, _ in slots)
    elif from_minute > 1415:
        with pytest.raises(HTTPException, match="confirm the available sessions"):
            study_material.schedule(plan, local_now, require_confirmation=True)
    else:
        with pytest.raises(HTTPException, match="tomorrow"):
            study_material.schedule(plan, local_now.astimezone(timezone.utc))


@pytest.mark.parametrize("zone_name,date_at_end", [
    ("Australia/Eucla", date(2028, 2, 29)),
    ("America/New_York", date(2030, 12, 31)),
])
def test_multiday_window_after_midnight_preserves_selected_dates(zone_name, date_at_end):
    zone = ZoneInfo(zone_name)
    next_day = date_at_end + timedelta(days=1)
    end = next_day + timedelta(days=1)
    local_now = datetime.combine(date_at_end, time(23, 58), zone)
    plan = config(
        start_date=date_at_end, end_date=end, timezone=zone_name,
        weekdays=[next_day.isoweekday(), end.isoweekday()],
        window_start=0, window_end=4, frequency=2, interval=2,
    )
    slots = study_material.schedule(plan, local_now.astimezone(timezone.utc))
    assert [(instant.astimezone(zone).date(), instant.astimezone(zone).minute) for instant, _ in slots] == [
        (next_day, 2), (next_day, 4), (end, 2), (end, 4),
    ]
    assert (plan.start_date, plan.end_date) == (date_at_end, end)


@pytest.mark.parametrize("interval,unit,window,maximum,duration,count", [
    (10, None, 70, 5, 1, 5),
    (15, None, 44, 3, 7, 2),
    (30, None, 117, 4, 14, 3),
    (60, None, 200, 3, 30, 3),
    (37, "minutes", 200, 60, 1, 5),
    (120, "hours", 250, 3, 7, 2),
    (720, "hours", 740, 2, 14, 1),
    (1, "minutes", 3, 2, 30, 2),
])
def test_interval_and_maximum_keep_existing_cadence(interval, unit, window, maximum, duration, count):
    zone = ZoneInfo("Asia/Kathmandu")
    start = date(2032, 2, 28)
    from_minute = 6 * 60 + 17
    plan = config(
        start_date=start, end_date=start + timedelta(days=duration - 1),
        weekdays=list(range(1, 8)), timezone=zone.key,
        window_start=from_minute, window_end=from_minute + window,
        interval=interval, interval_unit=unit, frequency=maximum,
    )
    before = datetime.combine(start - timedelta(days=1), time(22), zone)
    slots = study_material.schedule(plan, before)
    assert len(slots) == duration * count
    for offset in range(duration):
        day = start + timedelta(days=offset)
        local = [instant.astimezone(zone) for instant, _ in slots[offset * count:(offset + 1) * count]]
        assert [value.date() for value in local] == [day] * count
        assert [value.hour * 60 + value.minute for value in local] == [
            from_minute + index * window // count for index in range(1, count + 1)
        ]
        assert all(right - left >= timedelta(minutes=interval) for left, right in zip(local, local[1:]))
    if count < maximum:
        with pytest.raises(HTTPException, match="confirm the available sessions") as error:
            study_material.schedule(plan, before, require_confirmation=True)
        assert error.value.status_code == 409
        reviewed = [int(instant.timestamp() * 1000) for instant, _ in slots]
        accepted = plan.model_copy(update={"confirmed_slots": reviewed})
        assert study_material.schedule(accepted, before, require_confirmation=True) == slots


@pytest.mark.parametrize("overrides", [
    {"interval": 0}, {"interval": -5}, {"interval": 12.5}, {"interval": "120"},
    {"interval": 721}, {"interval": True}, {"interval": 45, "interval_unit": "hours"},
    {"interval_unit": "days"}, {"frequency": 0}, {"frequency": -1},
    {"frequency": 2.5}, {"frequency": 61}, {"frequency": 10 ** 30},
])
def test_api_rejects_invalid_interval_and_maximum(overrides):
    app.dependency_overrides[study_plans.owner] = lambda: str(uuid4())
    try:
        body = config().model_dump(mode="json") | {"id": str(uuid4())} | overrides
        result = TestClient(app).post("/api/v1/study-plans", json=body)
        assert result.status_code == 422
    finally:
        app.dependency_overrides.pop(study_plans.owner, None)


def test_confirmation_is_invalidated_when_a_reviewed_occurrence_expires():
    start = date(2028, 2, 28)
    plan = config(
        timezone="UTC", start_date=start, end_date=start + timedelta(days=1),
        weekdays=[start.isoweekday(), (start + timedelta(days=1)).isoweekday()],
        window_start=540, window_end=600, interval=20, frequency=4,
    )
    before = datetime.combine(start, time(9, 10), timezone.utc)
    reviewed = study_material.schedule(plan, before)
    confirmed = plan.model_copy(update={
        "confirmed_slots": [int(instant.timestamp() * 1000) for instant, _ in reviewed]
    })
    assert study_material.schedule(confirmed, before, require_confirmation=True) == reviewed
    after = before + timedelta(minutes=5)
    with pytest.raises(HTTPException, match="confirm the available sessions"):
        study_material.schedule(confirmed, after, require_confirmation=True)


@pytest.mark.parametrize("zone_name,spring,fall", [
    ("America/New_York", date(2027, 3, 14), date(2027, 11, 7)),
    ("Europe/Berlin", date(2027, 3, 28), date(2027, 10, 31)),
])
def test_dst_gap_is_rejected_and_fold_is_scheduled_once(zone_name, spring, fall):
    zone = ZoneInfo(zone_name)
    gap = config(start_date=spring, end_date=spring, timezone=zone_name,
                 weekdays=[spring.isoweekday()], window_start=90, window_end=150,
                 frequency=1, interval=30)
    with pytest.raises(HTTPException, match="daylight-saving gap"):
        study_material.schedule(gap, datetime.combine(spring, time.min, zone))
    fold_hour = 1 if zone_name.startswith("America/") else 2
    fold_minute = fold_hour * 60 + 30
    repeated = gap.model_copy(update={"start_date": fall, "end_date": fall, "weekdays": [fall.isoweekday()],
                                      "window_start": fold_minute - 30, "window_end": fold_minute})
    expected = datetime.combine(fall, time(fold_hour), zone).astimezone(timezone.utc)
    assert study_material.schedule(repeated, datetime.combine(fall, time.min, zone)) == [(expected, "quiz")]
    near_fold = datetime.combine(fall, time(fold_hour, 58), zone)
    cutoff = study_material.schedule_cutoff(near_fold)
    assert cutoff == near_fold.astimezone(timezone.utc)


def test_generation_expiry_reuses_content_on_corrected_retry(monkeypatch):
    user_id = str(uuid4())
    source_id = uuid4()
    plan_id = uuid4()
    clock = [now]
    records = {}
    generation_calls = []
    app.dependency_overrides[study_plans.owner] = lambda: user_id
    monkeypatch.setattr(study_plans, "utc_now", lambda: clock[0])

    def row(table, owner, key):
        assert owner == user_id
        if table == "study_sources" and key == source_id:
            return {"id": str(source_id), "title": "Eclipses", "sections": []}
        return records.get(str(key))

    def insert(table, payload):
        records[payload["id"]] = {"status": "active", "progress": {}, **payload}

    def generate(generation_id, settings, sections, slots, previous_sessions=()):
        generation_calls.append(generation_id)
        clock[0] = datetime(2026, 11, 30, 7, tzinfo=timezone.utc)
        return [{"id": str(uuid4()), "at": instant.isoformat(), "mode": mode,
                 "preview": "Question", "items": [{"id": "kept"}]} for instant, mode in slots]

    monkeypatch.setattr(study_plans, "row", row)
    monkeypatch.setattr(study_plans, "insert", insert)
    monkeypatch.setattr(study_plans, "build_sessions", generate)
    client = TestClient(app)
    request = config(source_id=source_id, end_date=date(2026, 11, 30), frequency=1).model_dump(mode="json")
    request["id"] = str(plan_id)
    try:
        rejected = client.post("/api/v1/study-plans", json=request)
        assert rejected.status_code == 409
        assert not records
        corrected = request | {"start_date": "2026-12-02", "end_date": "2026-12-02"}
        accepted = client.post("/api/v1/study-plans", json=corrected)
        assert accepted.status_code == 200
        assert records[str(plan_id)]["sessions"][0]["items"] == [{"id": "kept"}]
        assert len(generation_calls) == 1
        assert client.post("/api/v1/study-plans", json=corrected).status_code == 200
        assert len(records) == 1
    finally:
        app.dependency_overrides.pop(study_plans.owner, None)
        study_plans.clear_schedule_draft(user_id, plan_id)


@pytest.mark.parametrize("mode, data", [
    ("quiz", {"question": "What is the central shadow called?", "options": ["Umbra", "Penumbra", "Corona", "Axis"],
              "correct": [0], "explanation": quote, "difficulty": "Medium"}),
    ("flashcards", {"front": "What is the central shadow called?", "back": "Umbra"}),
    ("summary", {"title": "Eclipse shadows", "paragraphs": [quote]}),
    ("keyPoints", {"point": quote}),
])
def test_validates_gemini_output_for_each_format(monkeypatch, mode, data):
    payload = {"items": [{"topic": "Eclipse shadows", "evidence": quote, **data}]}
    generate = lambda **kwargs: SimpleNamespace(text=json.dumps(payload))
    client = SimpleNamespace(models=SimpleNamespace(generate_content=generate))
    monkeypatch.setattr(study_material.summarizer_service, "_get_client", lambda: client)
    seen = []
    sections = study_material.sections_from_text(source)
    result = study_material.generate_items(mode, 1, sections, config(), seen)
    assert len(result) == 1
    assert result[0]["reference"] == sections[0]["label"]
    if mode == "quiz":
        assert result[0]["options"][result[0]["correct"][0]] == "Umbra"
    with pytest.raises(HTTPException, match="distinct"):
        study_material.generate_items(mode, 1, sections, config(), seen)
    payload["items"][0]["evidence"] = "An unsupported quotation from an unrelated document."
    with pytest.raises(HTTPException, match="verifiable"):
        study_material.generate_items(mode, 1, sections, config(), [])


def test_generation_mixed_invalid_response_and_outage_is_retryable(monkeypatch):
    class Unavailable(Exception):
        code = 503

    def generate(model, **kwargs):
        if model == "temporary-outage":
            raise Unavailable()
        return SimpleNamespace(text='{"items": []}')

    monkeypatch.setattr(study_material.summarizer_service, "_get_client",
                        lambda: SimpleNamespace(models=SimpleNamespace(generate_content=generate)))
    monkeypatch.setattr(study_material, "sleep", lambda *_: None)
    with pytest.raises(HTTPException) as caught:
        study_material.generate_items("quiz", 1, [{"id": "source", "label": "Source", "text": "A valid source statement contains meaningful educational information."}],
                                      config(), [], models=["invalid-output", "temporary-outage"])
    assert caught.value.status_code == 503
    assert "source verification" in caught.value.detail


def test_authenticated_plan_progress_and_ownership(monkeypatch):
    records = {}
    identity = [str(uuid4())]
    clock = [now]
    app.dependency_overrides[study_plans.owner] = lambda: identity[0]
    monkeypatch.setattr(study_plans, "utc_now", lambda: clock[0])
    monkeypatch.setattr(study_plans, "row", lambda table, owner, key: records.get((table, owner, str(key))))

    def insert(table, record):
        stored = {
            "progress": {}, "status": "active", "revision": 0, **record
        }
        records[table, record["user_id"], record["id"]] = stored
        return [stored]

    def update(record, changes):
        record.update(changes)
        return record

    generated = []

    def generate(mode, quantity, sections, config, seen, **kwargs):
        generated.append(quantity)
        indices = range(len(seen), len(seen) + quantity)
        if mode == "flashcards":
            batch = [{"front": f"Eclipse concept {index}?", "back": "Umbra"} for index in indices]
        else:
            batch = [{"question": f"Eclipse question {index}?", "options": ["Umbra", "Corona", "Axis"],
                      "correct": [0], "explanation": quote, "evidence": quote} for index in indices]
        field = "front" if mode == "flashcards" else "question"
        seen.extend(item[field] for item in batch)
        return batch

    monkeypatch.setattr(study_plans, "insert", insert)
    monkeypatch.setattr(study_plans, "update", update)
    monkeypatch.setattr(study_material, "generate_items", generate)
    client = TestClient(app)
    root = "/api/v1/study-plans"
    try:
        prepared = client.post(root + "/sources", data={"raw_text": source})
        assert prepared.status_code == 200, prepared.text
        assert client.post(root + "/sources", data={"raw_text": source}).json() == prepared.json()
        assert len(records) == 1
        request = config(source_id=prepared.json()["id"], frequency=1,
                         end_date=date(2026, 11, 30)).model_dump(mode="json") | {"id": str(uuid4())}
        created = client.post(root, json=request)
        assert created.status_code == 200, created.text
        assert created.json()["config"]["content_type"] == "quiz"
        assert "modes" not in created.json()["config"]
        assert {event["mode"] for event in created.json()["events"]} == {"quiz"}
        assert client.post(root, json=request).json() == created.json()
        assert created.json()["config"]["quiz_count"] == 1
        assert generated == [1]
        plan = root + "/" + request["id"]
        assert client.patch(plan + "/status", json={"status": "paused"}).json()["events"][0]["status"] == "paused"
        assert client.patch(plan + "/status", json={"status": "active"}).status_code == 200
        session = plan + "/sessions/" + created.json()["events"][0]["id"]
        questions = client.get(session).json()["items"]
        assert len(questions) == 1 and len(questions[0]["options"]) == 3
        assert all("correct" not in item and "explanation" not in item for item in questions)
        clock[0] = datetime.fromisoformat(client.get(session).json()["at"]) + timedelta(seconds=1)
        assert client.put(session + "/progress", json={"answers": {}}).status_code == 422
        finished = client.put(session + "/progress", json={"answers": {item["id"]: [0] for item in questions}})
        assert finished.json()["progress"]["score"] == 1
        settings = created.json()["config"]
        edited = client.put(plan, json=settings | {"start_date": "2026-12-02", "end_date": "2026-12-02"})
        assert edited.status_code == 200, edited.text
        assert edited.json()["events"][0]["status"] == "completed"
        assert client.get(session).json()["progress"]["score"] == 1
        changed = client.put(plan, json=settings | {"end_date": "2026-12-02", "content_type": "flashcards", "flashcard_count": 3})
        assert changed.status_code == 422
        assert client.get(session).json()["progress"]["score"] == 1
        original = identity[0]
        identity[0] = str(uuid4())
        assert client.get(session).status_code == 404
        assert client.put(session + "/progress", json={"answers": {}}).status_code == 404
        identity[0] = original
        assert client.patch(plan + "/status", json={"status": "deleted"}).status_code == 200
        assert client.get(session).status_code == 404
    finally:
        app.dependency_overrides.pop(study_plans.owner, None)


def test_cancel_session_leaves_plan_and_other_sessions_intact(monkeypatch):
    user_id = str(uuid4())
    plan_id = uuid4()
    s1, s2, s3 = uuid4(), uuid4(), uuid4()
    future_1 = (datetime.now(timezone.utc) + timedelta(hours=2)).isoformat()
    future_2 = (datetime.now(timezone.utc) + timedelta(hours=3)).isoformat()
    past_3 = (datetime.now(timezone.utc) - timedelta(hours=1)).isoformat()
    stored = {
        "id": str(plan_id),
        "user_id": user_id,
        "source_id": str(uuid4()),
        "title": "Biology Notes",
        "status": "active",
        "revision": 1,
        "config": {
            "content_type": "quiz",
            "timezone": "UTC",
            "reminders": True,
            "start_date": date.today().isoformat(),
            "end_date": (date.today() + timedelta(days=7)).isoformat(),
            "weekdays": [1, 2, 3, 4, 5, 6, 7],
            "window_start": 0,
            "window_end": 1439,
        },
        "sessions": [
            {"id": str(s1), "mode": "quiz", "at": future_1, "preview": "Topic A", "items": []},
            {"id": str(s2), "mode": "quiz", "at": future_2, "preview": "Topic B", "items": []},
            {"id": str(s3), "mode": "quiz", "at": past_3, "preview": "Topic C", "items": []},
        ],
        "progress": {
            str(s3): {"completed": True, "score": 3, "out_of": 3},
        },
    }

    monkeypatch.setattr(study_plans, "plan", lambda uid, pid: stored if uid == user_id and str(pid) == stored["id"] else None)

    def fake_update(data, changes):
        stored.update(changes)
        stored["revision"] += 1
        return stored

    monkeypatch.setattr(study_plans, "update", fake_update)
    app.dependency_overrides[study_plans.owner] = lambda: user_id
    try:
        client = TestClient(app)
        # Cancel only s1
        resp = client.delete(f"/api/v1/study-plans/{plan_id}/sessions/{s1}")
        assert resp.status_code == 200
        body = resp.json()
        assert body["status"] == "active"
        statuses = {e["id"]: e["status"] for e in body["events"]}
        assert statuses[str(s1)] == "cancelled"
        assert statuses[str(s2)] == "scheduled"
        assert statuses[str(s3)] == "completed"

        # Completed session cannot be cancelled
        completed_resp = client.delete(f"/api/v1/study-plans/{plan_id}/sessions/{s3}")
        assert completed_resp.status_code == 409

        # Pause + resume keeps s1 cancelled and restores s2
        pause_resp = client.patch(f"/api/v1/study-plans/{plan_id}/status", json={"status": "paused"})
        assert pause_resp.status_code == 200
        paused_statuses = {e["id"]: e["status"] for e in pause_resp.json()["events"]}
        assert paused_statuses[str(s1)] == "cancelled"
        assert paused_statuses[str(s2)] == "paused"

        resume_resp = client.patch(f"/api/v1/study-plans/{plan_id}/status", json={"status": "active"})
        assert resume_resp.status_code == 200
        resumed_statuses = {e["id"]: e["status"] for e in resume_resp.json()["events"]}
        assert resumed_statuses[str(s1)] == "cancelled"
        assert resumed_statuses[str(s2)] == "scheduled"
        assert resumed_statuses[str(s3)] == "completed"
    finally:
        app.dependency_overrides.pop(study_plans.owner, None)
