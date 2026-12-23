import json
import logging
import sqlite3
from asyncio import gather
from collections import OrderedDict
from datetime import date, datetime, timedelta, timezone
from threading import BoundedSemaphore, Lock
from time import monotonic
from typing import Annotated, Literal
from uuid import UUID, uuid5, NAMESPACE_URL

from fastapi import APIRouter, BackgroundTasks, Depends, File, Form, Header, HTTPException, Response, UploadFile
from pydantic import AwareDatetime, BaseModel
from postgrest.exceptions import APIError
from starlette.concurrency import run_in_threadpool
from starlette.responses import JSONResponse

from app.core.security import get_current_user
from app.core.supabase_client import get_supabase_admin_client
from app.schemas.study_plan import CreateStudyPlan, PlanStatus, StudyConfig, StudyProgress, StudyDeliveryPreferences
from app.schemas.study_recommendation import StudyRecommendationRequest, StudyRecommendationResponse
from app.services.extractor_service import extractor_service
from app.services.study_material import (
    build_sessions, fail, reminder_expiration, schedule, schedule_cutoff, schedule_zone, sections_from_text,
    _local_instant, item_fingerprint, prepare_first_items, validate_learning_capacity, VERIFICATION_ERROR,
)
from app.services.summary_service import summary_storage_service
from app.services.study_recommendations import recommend_study, source_analysis
from app.services import study_creation_jobs, study_notification_grants
from app.services.study_performance import assessment, recommended_difficulty, daily_statistics, notification_priority, should_yield_daily_capacity

router = APIRouter()
logger = logging.getLogger(__name__)
timing_log = logging.getLogger("uvicorn.error.study_planner")
STORAGE_ERROR = "Study-plan storage is unavailable. Please try again."
NON_CONTENT_FIELDS = {"weekdays", "start_date", "end_date", "timezone", "window_start",
                      "window_end", "interval", "interval_unit", "frequency", "reminders", "difficulty_locked"}
_draft_lock = Lock()
_schedule_drafts = OrderedDict()
_first_item_drafts = OrderedDict()
_creation_capacity = BoundedSemaphore(2)


def content_settings(config):
    return {key: value for key, value in config.items() if key not in NON_CONTENT_FIELDS}


def generate_scheduled_content(user_id, generation_id, config, sections, slots, previous_sessions=()):
    # Retain generated material across schedule-only retries before the plan is saved.
    key = (user_id, generation_id)
    settings = content_settings(config.model_dump(mode="json", exclude={"id"}))
    with _draft_lock:
        draft = _schedule_drafts.get(key)
        if draft is not None and draft[0] <= monotonic():
            _schedule_drafts.pop(key)
            draft = None
    prior = draft[2] if draft and draft[1] == settings else []
    reusable = prior if len(prior) == len(slots) else []
    sessions = [
        {**item, "at": instant.isoformat()}
        for item, (instant, _) in zip(reusable, slots)
    ]
    if len(sessions) < len(slots):
        namespace = uuid5(generation_id, f"additional/{len(sessions)}") if sessions else generation_id
        sessions += build_sessions(namespace, config, sections, slots[len(sessions):],
                                   previous_sessions=[*previous_sessions, *prior])
    with _draft_lock:
        _schedule_drafts[key] = (monotonic() + 3600, settings, sessions)
        _schedule_drafts.move_to_end(key)
        if len(_schedule_drafts) > 32:
            _schedule_drafts.popitem(last=False)
    return sessions


def clear_schedule_draft(user_id, generation_id):
    with _draft_lock:
        _schedule_drafts.pop((user_id, generation_id), None)


def validate_generated_schedule(sessions, config):
    now = utc_now()
    cutoff = schedule_cutoff(now)
    generated = [(datetime.fromisoformat(item["at"]), item["mode"]) for item in sessions]
    if any(instant <= cutoff for instant, _ in generated):
        fail("A reminder time has passed. Review the available times and retry. "
             "Generated content is kept for a schedule-only retry.", 409)
    try:
        available = set(schedule(config.model_copy(update={"device_time": None}), now, require_confirmation=True))
    except HTTPException as error:
        fail(f"{error.detail} Generated content is kept for a schedule-only retry.", 409)
    if len(generated) != len(set(generated)) or not set(generated).issubset(available):
        fail("The generated sessions no longer match the selected schedule. Review the window and retry. "
             "Generated content is kept for a schedule-only retry.", 409)


def owner(user=Depends(get_current_user)) -> str:
    return str(UUID(str(user.get("id") or user.get("sub"))))


Owner = Annotated[str, Depends(owner)]


def database():
    try:
        return get_supabase_admin_client()
    except Exception as error:
        storage_failure(error, "connect", "supabase")


def storage_failure(error: Exception, operation: str, table: str):
    # Upstream exception messages can contain request data or connection details.
    code = getattr(error, "code", None)
    safe_code = code if isinstance(code, str) and code.isascii() and code.isalnum() and len(code) <= 8 else "-"
    logger.warning("Study plan storage failed: operation=%s table=%s error_type=%s code=%s",
                   operation, table, type(error).__name__, safe_code)
    if safe_code == "PGRST205" and table in {"study_plans", "study_sources"}:
        logger.warning("Study Planner tables are missing from the Data API schema cache. "
                       "Verify backend/migrations/001_study_planner.sql in the configured Supabase project.")
    fail(STORAGE_ERROR, 503)


def execute(query, *, table: str, operation: str, allow_duplicate: bool = False):
    started = monotonic()
    try:
        data = query.execute().data
        if not isinstance(data, list):
            raise TypeError("Unexpected storage response")
        return data
    except APIError as error:
        if allow_duplicate and error.code == "23505":
            return []
        storage_failure(error, operation, table)
    except Exception as error:
        storage_failure(error, operation, table)
    finally:
        timing_log.info("study_storage operation=%s table=%s elapsed_ms=%d",
                        operation, table, (monotonic() - started) * 1000)


def row(table, user_id, record_id):
    query = database().table(table).select("*").eq("user_id", user_id).eq("id", str(record_id)).limit(1)
    data = execute(query, table=table, operation="select")
    return data[0] if data else None


def insert(table, payload):
    return execute(database().table(table).insert(payload), table=table, operation="insert", allow_duplicate=True)


def plan(user_id, plan_id):
    data = row("study_plans", user_id, plan_id)
    if data is None or data["status"] == "deleted":
        fail("This study plan is unavailable.", 404)
    return data


def update(data, changes):
    query = (database().table("study_plans").update({**changes, "revision": data["revision"] + 1})
             .eq("user_id", data["user_id"]).eq("id", data["id"]).eq("revision", data["revision"]))
    result = execute(query, table="study_plans", operation="update")
    if not result:
        fail("The plan changed while you were working. Refresh and try again.", 409)
    return result[0]


def utc_now():
    return datetime.now(timezone.utc)


def saved_content_type(config):
    legacy = config.get("modes")
    return config.get("content_type") or (legacy[0] if isinstance(legacy, list) and len(legacy) == 1 else None)


def event(data, session, now):
    progress = data["progress"].get(session["id"], {})
    instant = datetime.fromisoformat(session["at"])
    zone = schedule_zone(data["config"].get("timezone", "UTC"))
    local = instant.astimezone(zone)
    config = data["config"]
    minute = local.hour * 60 + local.minute
    within_plan = (not config.get("start_date") or local.date() >= date.fromisoformat(config["start_date"])) and (
        not config.get("end_date") or local.date() <= date.fromisoformat(config["end_date"])) and (
        not config.get("weekdays") or local.isoweekday() in config["weekdays"]) and (
        config.get("window_start") is None or minute >= config["window_start"]) and (
        config.get("window_end") is None or minute <= config["window_end"])
    expiry = reminder_expiration(instant, zone)
    window_end = data["config"].get("window_end")
    delivery_deadline = expiry
    if window_end is not None:
        local_end = instant.astimezone(zone).replace(
            hour=window_end // 60, minute=window_end % 60, second=0, microsecond=0, fold=0,
        )
        delivery_deadline = min(expiry, local_end.astimezone(timezone.utc) + timedelta(minutes=1))
    past = instant <= now
    ready = bool(session["items"])
    missed_preparation = (
        progress.get("delivery_reason") == "content_not_ready"
        or (past and not ready and data["status"] == "active" and config["reminders"] and within_plan)
    )
    suppression = progress.get("delivery_status")
    status = ("completed" if progress.get("completed") else
              "cancelled" if data["status"] == "deleted" else
              suppression if suppression in {"paused", "cancelled", "failed", "suppressed"} or (suppression == "deferred" and not past) else
              "paused" if data["status"] == "paused" and (not past or progress.get("paused_at") or not data.get("progress")) else
              "missed" if missed_preparation or now >= delivery_deadline else "scheduled" if not past else "pending")
    quiz = next(iter(session["items"]), None) if session["mode"] == "quiz" else None
    quiz_preview = None
    if quiz and "question" in quiz:
        quiz_preview = {key: quiz[key] for key in ("id", "question", "options") if key in quiz}
        if (answer := progress.get("answers", {}).get(quiz["id"])) is not None:
            quiz_preview.update(answer=answer, correct=quiz["correct"], explanation=quiz.get("explanation"),
                                recorded_at=progress.get("item_recorded_at", {}).get(quiz["id"]))
    first = session["items"][0] if ready else {}
    learning_preview = {
        "summary": lambda: next(iter(first.get("paragraphs", [])), first.get("title", "")),
        "flashcards": lambda: first.get("front", ""),
        "keyPoints": lambda: first.get("point", ""),
        "quiz": lambda: first.get("question", ""),
    }[session["mode"]]()
    return {key: value for key, value in session.items() if key not in {
        "items", "preparation_failed", "preparation_error_code",
    }} | {
        "status": status, "plan_id": data["id"], "source_id": data["source_id"],
        "content_state": "ready" if ready else "failed" if session.get("preparation_failed") else "preparing",
        **({"content_error_code": session.get("preparation_error_code")} if not ready else {}),
        "title": data["title"], "plan_status": data["status"],
        "score": progress.get("score"), "out_of": progress.get("out_of"),
        "learning_preview": learning_preview[:320],
        "assigned_count": len(session["items"]),
        "reviewed_count": len(progress.get("reviewed", [])),
        **({"quiz_type": session.get("quiz_type", config.get("quiz_type"))}
           if session["mode"] == "quiz" else {}),
        **({"quiz_question_count": len(session["items"]) if ready else config.get("quiz_count", 1),
            "quiz_answered_count": len(progress.get("answers", {}))}
           if session["mode"] == "quiz" else {}),
        **({"quiz_preview": quiz_preview} if quiz_preview else {}),
        "recorded_at": progress.get("recorded_at"),
        "delivery_reason": "content_not_ready" if missed_preparation else progress.get("delivery_reason"),
        "expires_at": expiry.isoformat(), "delivery_deadline": delivery_deadline.isoformat(),
        "reminders": ready and within_plan and data["config"]["reminders"] and not progress.get("reminder_skipped") and saved_content_type(data["config"]) == session["mode"],
    }


def plan_response(data, preparation=None):
    now = utc_now()
    entries = [event(data, item, now) for item in data["sessions"]]
    if any(entry["content_state"] != "ready" for entry in entries):
        if preparation is None:
            try:
                job = study_creation_jobs.get(data["user_id"], str(data["id"]))
            except sqlite3.Error:
                job = None
            if job:
                preparation = (job["stage"], job["error"], job["error_code"])
        for entry in entries:
            apply_preparation_state(entry, preparation)
    return {"id": data["id"], "title": data["title"], "status": data["status"],
            "config": data["config"], "events": entries}


def apply_preparation_state(entry, preparation):
    if entry["content_state"] == "ready":
        return
    stage, error, code = preparation or (None, None, None)
    entry["content_state"] = "failed" if stage in {None, "completed", "failed"} else "preparing"
    if stage == "failed":
        entry["content_error"] = error
        entry["content_error_code"] = 502 if error == VERIFICATION_ERROR else code


def source_response(source):
    from app.services.study_coverage import source_requirements, source_item_limits, inventory
    requirements = source_requirements(source["sections"])
    limits = source_item_limits(source["sections"])
    return {"id": source["id"], "title": source["title"], "word_count": source_analysis(source).word_count,
            "topics": [{"id": section["id"], "label": section["label"], "required_units": requirements[section["id"]], "distinct_items": limits[section["id"]], "evidence_units": {unit.id: unit.importance == "essential" for unit in inventory([section]) if unit.importance != "supplementary"}, "word_count": len(section["text"].split())} for section in source["sections"]]}


@router.post("/sources")
def prepare_source(
    user_id: Owner,
    file: UploadFile | None = File(None),
    raw_text: str | None = Form(None),
    document_id: UUID | None = Form(None),
    summary_id: UUID | None = Form(None),
):
    if sum(value is not None for value in (file, raw_text, document_id)) != 1:
        fail("Provide one source document or pasted text.")
    if document_id:
        existing = row("study_sources", user_id, document_id)
        if existing:
            return source_response(existing)
        document = summary_storage_service.get_complete_document(user_id, str(document_id))
        if not document:
            fail("The full original source is unavailable. Select the original document to continue.", 404)
        text = extractor_service.validate_content_length(document["extracted_text"])
        # Retain the original filename (including its extension) for the planner.
        # The generated title is only a fallback for legacy document metadata.
        title = document.get("title")
        if not title and summary_id:
            summary = summary_storage_service.get_summary_by_id(user_id, str(summary_id))
            if summary and summary.document_id == str(document_id):
                title = summary.title
        title = title or "Study material"
        source_id = str(document_id)
    else:
        if file:
            if file.size is not None and file.size > 50 * 1024 * 1024:
                fail("The document exceeds the 50 MB upload limit.", 413)
            text, title, kind = extractor_service.extract_from_upload(file, preserve_structure=True)
        else:
            text, title = extractor_service.extract_from_raw_text(raw_text)
        source_id = str(uuid5(NAMESPACE_URL, f"{user_id}/{title}/{text}"))
        if file:
            insert("documents", {"id": source_id, "user_id": user_id, "title": (file.filename or title).split("/")[-1].split("\\")[-1],
                                 "type": kind, "source_type": "document", "word_count": extractor_service.count_words(text),
                                 "size_bytes": len(text.encode("utf-8")), "status": "ready", "extracted_text": text})
    prepared = {"id": source_id, "user_id": user_id, "title": title,
                "word_count": extractor_service.count_words(text), "sections": sections_from_text(text)}
    inserted = insert("study_sources", prepared)
    if inserted:
        return source_response(inserted[0])
    # A retry can race with the first upload. Only an owner-scoped stored
    # record can be returned as ready when the insert didn't return a row.
    saved = row("study_sources", user_id, source_id)
    if saved is None:
        fail("Could not save this study material. Please retry.", 409)
    return source_response(saved)


@router.get("/sources/{source_id}")
def get_source(source_id: UUID, user_id: Owner):
    source = row("study_sources", user_id, source_id)
    if source is None:
        fail("The original study source is unavailable.", 404)
    return source_response(source)


def recommendation_used_today(user_id, preferences):
    local_now = utc_now().astimezone(schedule_zone(preferences["timezone"]))
    day_start = local_now.replace(hour=0, minute=0, second=0, microsecond=0)
    records = execute(database().table("study_delivery_log").select("attempted_at").eq("user_id", user_id)
                      .gte("attempted_at", day_start.isoformat()).lte("attempted_at", local_now.isoformat())
                      .neq("state", "suppressed"), table="study_delivery_log", operation="select")
    return len(records)


@router.post("/sources/{source_id}/recommendation", response_model=StudyRecommendationResponse)
def get_recommendation(
    source_id: UUID, request: StudyRecommendationRequest, user_id: Owner,
):
    source = row("study_sources", user_id, source_id)
    if source is None:
        fail("The original study source is unavailable.", 404)
    # A new wizard starts with editable defaults instead of inheriting another plan's window.
    preferences = delivery_preferences(user_id)
    existing = user_plans(user_id) if preferences.get('daily_limit') else []
    used = recommendation_used_today(user_id, preferences) if preferences.get('daily_limit') else 0
    return recommend_study(source, request, utc_now, delivery=preferences, existing_plans=existing, used_today=used)


@router.post("")
def create(config: CreateStudyPlan, user_id: Owner):
    return plan_response(create_plan(config, user_id))


def create_plan(config, user_id, *, stage=None, checkpoint=()):
    started = monotonic()
    previous = row("study_plans", user_id, config.id)
    if previous is None or previous["config"].get("quiz_session_policy"):
        config = config.with_assigned_quiz(
            new_plan=previous is None or previous["config"].get("quiz_session_policy") == "single_mcq",
        )
    values = config.model_dump(mode="json", exclude={"id"}, exclude_none=True)
    if previous:
        if previous["config"] != values or previous["status"] == "deleted":
            fail("This submission ID already belongs to another plan configuration.", 409)
        return previous
    source = row("study_sources", user_id, config.source_id)
    if source is None:
        fail("The original study source is unavailable.", 404)
    slots = schedule(config, utc_now(), require_confirmation=True)
    timing_log.info("study_creation validated mode=%s sessions=%d elapsed_ms=%d",
                    config.content_type, len(slots), (monotonic() - started) * 1000)
    prepared_at = monotonic()
    if stage is None:
        sessions = generate_scheduled_content(user_id, config.id, config, source["sections"], slots)
    elif checkpoint and len(checkpoint) == len(slots):
        stage("organizing")
        sessions = [{**item, "at": instant.isoformat()} for item, (instant, _) in zip(checkpoint, slots)]
    else:
        stage("preparing")
        sessions = build_sessions(config.id, config, source["sections"], slots, previous_sessions=checkpoint,
                                  on_organizing=lambda: stage("organizing"))
    if stage is not None:
        stage("organizing", sessions=sessions)
    validate_generated_schedule(sessions, config)
    timing_log.info("study_creation organized mode=%s sessions=%d elapsed_ms=%d",
                    config.content_type, len(sessions), (monotonic() - prepared_at) * 1000)
    if stage is not None:
        stage("saving")
    inserted = insert("study_plans", {"id": str(config.id), "user_id": user_id, "source_id": source["id"],
                                      "title": source["title"], "config": values, "sessions": sessions})
    saved = inserted[0] if inserted else plan(user_id, config.id)
    if saved["config"] != values:
        fail("This submission ID already belongs to another plan configuration.", 409)
    clear_schedule_draft(user_id, config.id)
    timing_log.info("study_creation saved mode=%s sessions=%d elapsed_ms=%d",
                    config.content_type, len(sessions), (monotonic() - started) * 1000)
    return saved


def persist_creation_schedule(config, user_id, values, source, slots):
    now = utc_now()
    if any(instant <= now for instant, _ in slots):
        fail("A reminder time has passed. Review and confirm the available times before saving.", 409)
    pending = [{"id": str(uuid5(config.id, f"{instant.isoformat()}/{mode}")),
                "at": instant.isoformat(), "mode": mode, "preview": "", "items": []}
               for instant, mode in slots]
    inserted = insert("study_plans", {"id": str(config.id), "user_id": user_id,
                                     "source_id": source["id"], "title": source["title"],
                                     "config": values, "sessions": pending})
    return inserted[0] if inserted else plan(user_id, config.id)


def run_creation_job(user_id, plan_id):
    if not _creation_capacity.acquire(blocking=False):
        return
    job = None
    try:
        job = study_creation_jobs.claim(user_id, plan_id)
        if job is None:
            return

        def stage(name, **kwargs):
            if not study_creation_jobs.set_stage(job, name, **kwargs):
                fail("Study plan preparation was interrupted. Please retry.", 503)

        started = monotonic()
        config = CreateStudyPlan.model_validate_json(job["request"])
        saved = row("study_plans", user_id, plan_id)
        if saved is None:
            source = row("study_sources", user_id, config.source_id)
            if source is None:
                fail("The original study source is unavailable.", 404)
            slots = schedule(config, utc_now(), require_confirmation=True)
            validate_learning_capacity(config, source["sections"], slots)
            saved = persist_creation_schedule(config, user_id, json.loads(job["config"]), source, slots)
        pending = [item for item in saved["sessions"] if not item["items"]]
        if saved["status"] == "deleted" or not pending:
            stage("completed")
            return
        source = row("study_sources", user_id, config.source_id)
        if source is None:
            fail("The original study source is unavailable.", 404)
        now = utc_now()
        ordered = sorted(saved["sessions"], key=lambda item: (
            datetime.fromisoformat(item["at"]) <= now,
            datetime.fromisoformat(item["at"]),
        ))
        slots = [(datetime.fromisoformat(item["at"]), item["mode"]) for item in ordered]
        checkpoint = json.loads(job["sessions"]) if job["sessions"] else []
        first = ordered[0]
        with _draft_lock:
            draft = _first_item_drafts.pop((user_id, config.id), None)
        values = content_settings(json.loads(job["config"]))
        early_items = draft[2] if draft and draft[0] > monotonic() and draft[1] == values else []
        if not early_items and not first["items"] and len(slots) > 1 and now < slots[0][0] <= now + timedelta(minutes=3):
            early_items = prepare_first_items(config, source["sections"], slots)

        def publish(assignments):
            prepared = {item["id"]: item for item in assignments}
            for attempt in range(3):
                current = plan(user_id, plan_id)
                progress = {key: dict(value) for key, value in current["progress"].items()}
                sessions = []
                for item in current["sessions"]:
                    ready = prepared.get(item["id"])
                    if ready and not item["items"]:
                        if datetime.fromisoformat(item["at"]) <= utc_now():
                            details = progress.setdefault(item["id"], {})
                            details["reminder_skipped"] = True
                            if current["config"]["reminders"]:
                                details.setdefault("delivery_reason", "content_not_ready")
                        item = {**ready, "at": item["at"]}
                    sessions.append(item)
                try:
                    update(current, {"sessions": sessions, "progress": progress})
                    return
                except HTTPException as error:
                    if error.status_code != 409 or attempt == 2:
                        raise

        def publish_first(assignment):
            stage("preparing")
            publish([assignment])
            timing_log.info("study_creation first_session_ready elapsed_ms=%d", (monotonic() - started) * 1000)

        stage("preparing")
        generated = checkpoint if len(checkpoint) == len(slots) else build_sessions(
            config.id, config, source["sections"], slots,
            previous_sessions=[*checkpoint, *(item for item in saved["sessions"] if item["items"])],
            on_organizing=lambda: stage("organizing"), on_first_ready=publish_first,
            fixed_sessions=[item for item in saved["sessions"] if item["items"]],
            first_session=first if first["items"] else None,
            **({"early_items": early_items} if early_items else {}))
        prepared_ids = {item["id"] for item in generated}
        if any(item["id"] not in prepared_ids for item in pending):
            fail("The prepared material does not match the saved schedule.", 409)
        stage("saving", sessions=generated)
        publish(generated)
        stage("completed")
        timing_log.info("study_creation content_ready sessions=%d elapsed_ms=%d", len(generated), (monotonic() - started) * 1000)
    except Exception as error:
        try:
            if job is not None:
                known = isinstance(error, HTTPException) and isinstance(error.detail, str)
                if known and error.status_code in {502, 503, 504} and study_creation_jobs.defer_retry(job):
                    timing_log.info("study_creation queued one retry after transient HTTP %d", error.status_code)
                    return
                failed = study_creation_jobs.set_stage(
                    job, "failed",
                    error=error.detail if known else "We couldn’t prepare your study plan. Please retry.",
                    error_code=error.status_code if known else 503,
                )
                if failed:
                    saved = row("study_plans", user_id, plan_id)
                    if saved and saved["status"] != "deleted":
                        update(saved, {"sessions": [
                            item if item["items"] else {
                                **item, "preparation_failed": True,
                                "preparation_error_code": error.status_code if known else 503,
                            } for item in saved["sessions"]
                        ]})
        except (sqlite3.Error, HTTPException):
            logger.warning("study_creation could not store a failure status")
        logger.warning("study_creation interrupted error_type=%s status=%s",
                       type(error).__name__, getattr(error, "status_code", "-"))
    finally:
        _creation_capacity.release()


def creation_status(job, user_id, plan_id, saved=None):
    stage = job["stage"]
    if saved is None and stage == "completed":
        saved = plan(user_id, plan_id)
    return {
        "stage": stage,
        **({"events": plan_response(saved, (stage, job["error"], job["error_code"]))["events"]}
           if saved is not None else {}),
        **({"error": job["error"], "error_code": job["error_code"]} if stage == "failed" else {}),
    }


@router.post("/creation-jobs/prepare", status_code=204)
def prepare_creation(config: CreateStudyPlan, user_id: Owner):
    config = config.with_assigned_quiz(new_plan=True)
    slots = schedule(config, utc_now())
    if len(slots) < 2 or slots[0][0] > utc_now() + timedelta(minutes=3):
        return Response(status_code=204)
    source = row("study_sources", user_id, config.source_id)
    if source is None:
        fail("The original study source is unavailable.", 404)
    key = (user_id, config.id)
    values = content_settings(config.model_dump(mode="json", exclude={"id"}, exclude_none=True))
    with _draft_lock:
        cached = _first_item_drafts.get(key)
        if cached and cached[0] > monotonic() and cached[1] == values:
            return Response(status_code=204)
    items = prepare_first_items(config, source["sections"], slots)
    with _draft_lock:
        _first_item_drafts[key] = (monotonic() + 600, values, items)
        _first_item_drafts.move_to_end(key)
        if len(_first_item_drafts) > 32:
            _first_item_drafts.popitem(last=False)
    return Response(status_code=204)


@router.post("/creation-jobs", status_code=202)
async def start_creation(config: CreateStudyPlan, user_id: Owner, response: Response):
    started = monotonic()
    response.headers["Cache-Control"] = "no-store"
    if config.device_time is not None and abs(config.device_time - utc_now()).total_seconds() > 300:
        fail("Your device clock differs from the server. Set the device date and time automatically and retry.")
    plan_id = str(config.id)
    try:
        known = await run_in_threadpool(study_creation_jobs.get, user_id, plan_id)
    except sqlite3.Error as error:
        storage_failure(error, "status", "study_creation")
    if known:
        saved = await run_in_threadpool(row, "study_plans", user_id, plan_id)
        source = None if saved else await run_in_threadpool(row, "study_sources", user_id, config.source_id)
    else:
        # The original source and the idempotency check use independent,
        # owner-scoped reads. Both can run during the same network round trip.
        saved, source = await gather(
            run_in_threadpool(row, "study_plans", user_id, plan_id),
            run_in_threadpool(row, "study_sources", user_id, config.source_id),
            return_exceptions=True,
        )
        if isinstance(saved, BaseException):
            raise saved
    return await run_in_threadpool(save_creation, config, user_id, saved, source, started)


def save_creation(config, user_id, saved, source, started):
    if saved is None or saved["config"].get("quiz_session_policy"):
        config = config.with_assigned_quiz(
            new_plan=saved is None or saved["config"].get("quiz_session_policy") == "single_mcq",
        )
    values = config.model_dump(mode="json", exclude={"id"}, exclude_none=True)
    request = config.model_dump(mode="json") | {"confirmed_slots": config.confirmed_slots}
    plan_id = str(config.id)
    if saved and (saved["status"] == "deleted" or saved["config"] != values):
        fail("This submission ID already belongs to another plan configuration.", 409)
    if saved and all(item["items"] for item in saved["sessions"]):
        return {"stage": "completed", "events": plan_response(saved)["events"]}
    if saved is None:
        if isinstance(source, BaseException):
            raise source
        if source is None:
            fail("The original study source is unavailable.", 404)
        slots = schedule(config, utc_now(), require_confirmation=True)
        validate_learning_capacity(config, source["sections"], slots)
        request["confirmed_slots"] = [int(instant.timestamp() * 1000) for instant, _ in slots]
    try:
        job = study_creation_jobs.enqueue(user_id, plan_id, request, values, content_settings)
    except sqlite3.Error as error:
        storage_failure(error, "enqueue", "study_creation")
    if job is None:
        fail("This submission is already being processed with different settings.", 409)
    if saved is None:
        saved = persist_creation_schedule(config, user_id, values, source, slots)
        if saved["config"] != values or saved["status"] == "deleted":
            fail("This submission ID already belongs to another plan configuration.", 409)
    study_creation_jobs.wake_worker.set()
    timing_log.info("study_creation persisted sessions=%d elapsed_ms=%d", len(saved["sessions"]), (monotonic() - started) * 1000)
    return creation_status(job, user_id, plan_id, saved=saved)


@router.get("/creation-jobs/{plan_id}")
def get_creation(plan_id: UUID, user_id: Owner, response: Response):
    response.headers["Cache-Control"] = "no-store"
    try:
        job = study_creation_jobs.get(user_id, str(plan_id))
    except sqlite3.Error as error:
        storage_failure(error, "status", "study_creation")
    if job is None:
        fail("This study plan submission is unavailable.", 404)
    return creation_status(job, user_id, str(plan_id), saved=row("study_plans", user_id, plan_id))


@router.post("/{plan_id}/retry-preparation", status_code=202)
def retry_preparation(plan_id: UUID, user_id: Owner):
    saved = plan(user_id, plan_id)
    if all(item["items"] for item in saved["sessions"]):
        return {"stage": "completed"}
    values = saved["config"]
    request = {**values, "id": str(plan_id), "confirmed_slots": [
        int(datetime.fromisoformat(item["at"]).timestamp() * 1000)
        for item in saved["sessions"] if not item["items"]
    ]}
    try:
        existing = study_creation_jobs.get(user_id, str(plan_id))
        if (existing and existing["stage"] == "failed" and existing["error_code"] in {404, 422}
                and existing["error"] != VERIFICATION_ERROR):
            fail("Edit the plan’s content settings before trying again.", 422)
        if not existing and any(item.get("preparation_error_code") in {404, 422}
                                for item in saved["sessions"] if not item["items"]):
            fail("Edit the plan’s content settings before trying again.", 422)
        job = study_creation_jobs.enqueue(user_id, str(plan_id), request, values, content_settings)
    except sqlite3.Error as error:
        storage_failure(error, "retry", "study_creation")
    if job is None:
        fail("Preparation is already in progress.", 409)
    study_creation_jobs.wake_worker.set()
    return {"stage": job["stage"]}


@router.get("/events")
def events(user_id: Owner, response: Response, notification_material: bool = False):
    data = user_plans(user_id)
    now = utc_now()
    delivery = delivery_records(user_id) if data else {}
    preparation = {}
    if any(not session["items"] for plan_row in data for session in plan_row["sessions"]):
        try:
            preparation = study_creation_jobs.states(user_id)
        except sqlite3.Error:
            logger.warning("study_creation could not read active preparation states")
    if notification_material:
        response.headers["Cache-Control"] = "no-store"
    result = []
    for plan_row in data:
        for session in plan_row["sessions"]:
            entry = delivery_event(plan_row, session, now, delivery)
            apply_preparation_state(entry, preparation.get(str(plan_row["id"])))
            if notification_material:
                entry["educational_priority"] = notification_priority(plan_row, session, now)
            if (notification_material and plan_row["status"] == "active" and entry["reminders"]
                    and entry["status"] in {"scheduled", "pending", "deferred", "delivered"} and datetime.fromisoformat(entry["expires_at"]) > now):
                entry["notification"] = notification_payload(user_id, plan_row, session, entry["expires_at"])
            result.append(entry)
    return sorted(result, key=lambda entry: (entry["at"], -entry.get("educational_priority", 0)))


def notification_payload(user_id, data, session, expires_at):
    fields = {
        "quiz": {"id", "question", "options", "correct", "explanation"},
        "flashcards": {"id", "front", "back"},
        "summary": {"id", "title", "paragraphs"},
        "keyPoints": {"id", "point"},
    }[session["mode"]]
    quiz_type = session.get("quiz_type", data["config"].get("quiz_type"))
    return {
        "owner": user_id,
        "grant": study_notification_grants.issue(user_id, data["id"], session["id"], session["at"], expires_at),
        "deliveryGrant": study_notification_grants.issue(user_id, data["id"], session["id"], session["at"], expires_at, purpose="delivery-android"),
        "multipleAnswers": quiz_type == "Multiple-Answer Multiple Choice",
        "items": [{key: value for key, value in item.items() if key in fields} for item in session["items"]],
        "progress": {key: value for key, value in data["progress"].get(session["id"], {}).items()
                     if key in {"answers", "reviewed"}},
    }


def user_plans(user_id: str, *, include_deleted=False):
    query = database().table("study_plans").select("*").eq("user_id", user_id)
    if not include_deleted:
        query = query.neq("status", "deleted")
    return execute(query, table="study_plans", operation="select")


def delivery_preferences(user_id):
    rows = execute(database().table("study_delivery_preferences").select("*").eq("user_id", user_id).limit(1),
                   table="study_delivery_preferences", operation="select")
    defaults = StudyDeliveryPreferences().model_dump()
    return {key: rows[0].get(key, value) if rows else value for key, value in defaults.items()}


@router.get("/delivery/preferences")
def get_delivery_preferences(user_id: Owner):
    return delivery_preferences(user_id)


@router.put("/delivery/preferences")
def set_delivery_preferences(request: StudyDeliveryPreferences, user_id: Owner):
    schedule_zone(request.timezone)
    values = request.model_dump()
    execute(database().table("study_delivery_preferences").upsert({"user_id": user_id, **values}),
            table="study_delivery_preferences", operation="upsert")
    return values


@router.patch("/delivery/preferences/enabled")
def set_delivery_enabled(user_id: Owner, enabled: bool):
    execute(database().table("study_delivery_preferences").upsert({"user_id": user_id, "enabled": enabled}, default_to_null=False),
            table="study_delivery_preferences", operation="upsert")
    return {"enabled": enabled}


@router.patch("/delivery/preferences/timezone")
def update_delivery_timezone(user_id: Owner, timezone_id: str, initial_enabled: bool = True):
    schedule_zone(timezone_id)
    values = delivery_preferences(user_id)
    execute(database().table("study_delivery_preferences").upsert({"user_id": user_id, **values, "enabled": initial_enabled}, ignore_duplicates=True),
            table="study_delivery_preferences", operation="initialize")
    rows = execute(database().table("study_delivery_preferences").update({"timezone": timezone_id}).eq("user_id", user_id),
                   table="study_delivery_preferences", operation="timezone")
    return {"enabled": rows[0]["enabled"] if rows else values["enabled"]}


def reserve_delivery(data, session, platform="web"):
    now = utc_now()
    entry = event(data, session, now)
    if not entry["reminders"]:
        return "inactive"
    # Android's exact-alarm fallback and recovery job may be delayed by Doze.
    # Keep its existing native grace period, limited by the study window.
    grace = timedelta(hours=1) if platform == "android" else timedelta(minutes=2)
    deadline = min(datetime.fromisoformat(entry["delivery_deadline"]),
                   datetime.fromisoformat(session["at"]) + grace)
    preferences = delivery_preferences(data["user_id"])
    if preferences["daily_limit"] is not None and now < deadline:
        records = delivery_records(data["user_id"])
        if should_yield_daily_capacity(data["id"], user_plans(data["user_id"]), records, preferences, now,
                                       schedule_zone(preferences["timezone"])):
            insert("study_delivery_log", {"user_id": data["user_id"], "plan_id": data["id"], "session_id": session["id"],
                                          "scheduled_at": session["at"], "state": "suppressed", "reason": "fairness"})
            defer_restricted_session(data, session, "fairness")
            return "fairness"
    try:
        result = database().rpc("reserve_study_delivery", {
            "p_owner": data["user_id"], "p_plan": data["id"], "p_session": session["id"],
            "p_due": session["at"], "p_deadline": deadline.isoformat(),
            "p_zone": data["config"].get("timezone", "UTC"),
        }).execute().data
    except Exception as error:
        storage_failure(error, "reserve", "study_delivery_log")
    if result in {"quiet_hours", "daily_limit"}:
        defer_restricted_session(data, session, result)
    return result


@router.post("/{plan_id}/sessions/{session_id}/delivery")
def claim_delivery(plan_id: UUID, session_id: UUID, platform: Literal["web", "android"] = "web",
                   grant: Annotated[str, Header(alias="X-Study-Progress-Grant")] = ""):
    data, session = active_notification(plan_id, session_id, grant, purpose=f"delivery-{platform}")
    decision = reserve_delivery(data, session, platform)
    if decision == "allowed":
        return {"allowed": True, **({"material": notification_payload(data["user_id"], data, session,
                event(data, session, utc_now())["expires_at"])} if platform == "android" else {})}
    if platform == "android" and decision in {"quiet_hours", "daily_limit", "fairness"}:
        updated = plan(data["user_id"], plan_id)
        item = locate(updated, session_id)
        if item["at"] != session["at"]:
            entry = event(updated, item, utc_now())
            return {"allowed": False, "replacement": {"at": int(datetime.fromisoformat(item["at"]).timestamp()*1000),
                    "expires_at": int(datetime.fromisoformat(entry["expires_at"]).timestamp()*1000),
                    "delivery_deadline": int(datetime.fromisoformat(entry["delivery_deadline"]).timestamp()*1000),
                    "material": notification_payload(data["user_id"], updated, item, entry["expires_at"])}}
    return {"allowed": False}


@router.post("/{plan_id}/sessions/{session_id}/delivery-result")
def report_delivery(plan_id: UUID, session_id: UUID, presented: bool, platform: Literal["web", "android"] = "web",
                    grant: Annotated[str, Header(alias="X-Study-Progress-Grant")] = ""):
    user_id, due = study_notification_grants.verify(grant, plan_id, session_id, utc_now(), purpose=f"delivery-{platform}")
    execute(database().table("study_delivery_log").update({"state": "presented" if presented else "failed"})
            .eq("user_id", user_id).eq("plan_id", str(plan_id)).eq("session_id", str(session_id))
            .gte("scheduled_at", datetime.fromtimestamp(due, timezone.utc).isoformat())
            .lt("scheduled_at", datetime.fromtimestamp(due + 1, timezone.utc).isoformat()).eq("state", "reserved"),
            table="study_delivery_log", operation="presentation")
    return {"ok": True}


def delivery_records(user_id):
    result = []
    while True:
        batch = execute(database().table("study_delivery_log").select("*").eq("user_id", user_id)
                        .order("scheduled_at").order("session_id").range(len(result), len(result) + 499),
                        table="study_delivery_log", operation="select")
        result += batch
        if len(batch) < 500:
            break
    return {(item["plan_id"], item["session_id"], datetime.fromisoformat(item["scheduled_at"])): item for item in result}


def delivery_event(data, session, now, records):
    entry = event(data, session, now)
    record = records.get((data["id"], session["id"], datetime.fromisoformat(session["at"])) )
    if record:
        entry["delivery_state"] = record["state"]
        entry["delivery_reason"] = record.get("reason")
        if entry["status"] not in {"completed", "cancelled", "paused"}:
            if record["state"] == "suppressed":
                entry["status"] = "suppressed"
            elif record["state"] == "failed":
                entry["status"] = "failed"
            elif record["state"] == "presented" and now < datetime.fromisoformat(entry["expires_at"]):
                entry["status"] = "delivered"
    return entry


@router.get("/learning/progress")
def learning_progress(user_id: Owner, day: date | None = None, timezone_id: str = "UTC"):
    now = utc_now()
    zone = schedule_zone(timezone_id)
    plans = user_plans(user_id, include_deleted=True)
    records = delivery_records(user_id)
    statistics = daily_statistics(plans, day or now.astimezone(zone).date(), zone, now,
                                 lambda plan, item, instant: delivery_event(plan, item, instant, records)["status"])
    weak = []
    for data in plans:
        if data["status"] == "deleted":
            continue
        evidence = assessment(data, now)
        for topic in evidence:
            if topic["weak"]:
                matching = [item for item in data["sessions"] if any(
                    (question.get("reference") or question.get("topic")) == topic["topic"] for question in item["items"])]
                next_session = next((item for item in matching if datetime.fromisoformat(item["at"]) > now), matching[-1] if matching else None)
                weak.append({**topic, "title": data["title"], "plan_id": data["id"],
                             "session_id": next_session["id"] if next_session else None,
                             "difficulty": recommended_difficulty(data, evidence)})
    return {"daily": statistics, "weak_topics": weak}


def revise_future_material(user_id, plan_id):
    """Best-effort adaptation after durable progress; a failure leaves the valid plan intact."""
    try:
        preferences = delivery_preferences(user_id)
        if not (preferences["smart_revision"] or preferences["adaptive_difficulty"]):
            return
        current = plan(user_id, plan_id)
        if (current["status"] != "active" or saved_content_type(current["config"]) != "quiz"
                or current["config"].get("quiz_session_policy") or current["config"].get("reminders")):
            return
        now = utc_now()
        evidence = assessment(current, now)
        future = [item for item in current["sessions"] if item["mode"] == "quiz"
                  and datetime.fromisoformat(item["at"]) > now + timedelta(minutes=5)
                  and not current["progress"].get(item["id"], {}).get("answers")]
        if not future or not evidence:
            return
        # Prefer an already prepared alternative assignment, preserving total coverage.
        first = future[0]
        weak = {topic["topic"] for topic in evidence if topic["weak"]
                and datetime.fromisoformat(topic["next_revision"]) <= datetime.fromisoformat(first["at"])}
        def weight(session):
            return sum((item.get("reference") or item.get("topic")) in weak for item in session["items"])
        strongest = max(future, key=weight) if preferences["smart_revision"] else first
        replacements = {}
        if strongest is not first and weight(strongest) > weight(first):
            for target, source in ((first, strongest), (strongest, first)):
                replacements[target["id"]] = {**target, "items": [
                    {**item, "id": str(uuid5(UUID(target["id"]), str(index)))}
                    for index, item in enumerate(source["items"])]}
        target = replacements.get(first["id"], first)
        difficulty = recommended_difficulty(current, evidence) if preferences["adaptive_difficulty"] else current["config"]["quiz_difficulty"]
        if difficulty != current["config"]["quiz_difficulty"] and any(item.get("difficulty") != difficulty for item in target["items"]):
            source = row("study_sources", user_id, current["source_id"])
            if source:
                references = {item.get("reference") for item in target["items"]}
                config = StudyConfig.model_validate(current["config"])
                selected = [section["id"] for section in source["sections"]
                            if section["id"] in config.topics and section["label"] in references]
                if selected:
                    adapted = config.model_copy(update={"topics": selected, "quiz_difficulty": difficulty})
                    generated = build_sessions(uuid5(UUID(current["id"]), f'adaptive/{current["revision"]}'), adapted,
                                               source["sections"], [(datetime.fromisoformat(target["at"]), "quiz")])[0]
                    old_questions = {item_fingerprint("quiz", item) for item in target["items"]}
                    if (datetime.fromisoformat(target["at"]) > schedule_cutoff(utc_now())
                            and any(item_fingerprint("quiz", item) not in old_questions for item in generated["items"])):
                        replacements[target["id"]] = {**target, "items": [
                            {**item, "id": str(uuid5(UUID(target["id"]), str(index)))}
                            for index, item in enumerate(generated["items"])], "adaptive_difficulty": difficulty}
        if replacements:
            update(current, {"sessions": [replacements.get(item["id"], item) for item in current["sessions"]]})
    except Exception as error:
        logger.info("Study revision retained existing assignment: %s", type(error).__name__)


def presented_notifications(records, now):
    presented = {}
    for (plan_id, session_id, due), record in records.items():
        if due > now or record["state"] != "presented":
            continue
        key = (plan_id, session_id)
        stamp = datetime.fromisoformat(record["attempted_at"]) if record.get("attempted_at") else due
        if key not in presented or stamp > presented[key]:
            presented[key] = stamp
    return presented


def notification_history(data, now, records, presented):
    for item in data["sessions"]:
        progress = data["progress"].get(item["id"], {})
        stamp = presented.get((data["id"], item["id"]))
        if stamp is None or progress.get("notification_hidden"):
            continue
        material = next(iter(item.get("items", [])), {})
        yield {**delivery_event(data, item, now, records),
               "topic": material.get("topic") or item.get("preview"),
               "received_at": stamp.isoformat(),
               "read": bool(progress.get("notification_read"))}


@router.get("/history")
def history(user_id: Owner):
    rows = user_plans(user_id, include_deleted=True)
    now = utc_now()
    records = delivery_records(user_id)
    presented = presented_notifications(records, now)
    entries = [item for data in rows for item in notification_history(data, now, records, presented)]
    return sorted(entries, key=lambda item: datetime.fromisoformat(item["received_at"]), reverse=True)


def save_history_flags(data, user_id, ids, flag, value=True):
    for attempt in range(2):
        current = data["progress"]
        changed = {key: {**current.get(key, {}), flag: value} for key in ids
                   if bool(current.get(key, {}).get(flag)) != value}
        if not changed:
            return
        try:
            update(data, {"progress": {**current, **changed}})
            return
        except HTTPException as error:
            if error.status_code != 409 or attempt:
                raise
            data = row("study_plans", user_id, data["id"])
            if data is None:
                fail("This study plan is unavailable.", 404)


@router.patch("/history")
def mark_history_read(user_id: Owner):
    rows = user_plans(user_id, include_deleted=True)
    now = utc_now()
    records = delivery_records(user_id)
    presented = presented_notifications(records, now)
    for data in rows:
        unread = [item["id"] for item in notification_history(data, now, records, presented) if not item["read"]]
        if unread:
            save_history_flags(data, user_id, unread, "notification_read")
    return {"ok": True}


@router.patch("/{plan_id}/history/{session_id}")
def update_history(plan_id: UUID, session_id: UUID, user_id: Owner, hide: bool = False, read: bool = True):
    data = row("study_plans", user_id, plan_id)
    if data is None:
        fail("This study plan is unavailable.", 404)
    sid = str(session_id)
    presented = presented_notifications(delivery_records(user_id), utc_now())
    if (data["id"], sid) not in presented or not any(item["id"] == sid for item in data["sessions"]):
        fail("This reminder is unavailable.", 404)
    save_history_flags(data, user_id, [sid], "notification_hidden" if hide else "notification_read", True if hide else read)
    return {"ok": True}


@router.get("/{plan_id}")
def get_plan(plan_id: UUID, user_id: Owner):
    return plan_response(plan(user_id, plan_id))


@router.put("/{plan_id}")
def edit(plan_id: UUID, config: StudyConfig, user_id: Owner):
    current = plan(user_id, plan_id)
    if current["config"].get("quiz_session_policy") == "single_mcq" and (
        config.content_type != "quiz"
        or config.quiz_count != 1
        or config.quiz_type != "Single-Answer Multiple Choice"
        or set(config.topics) != set(current["config"]["topics"])
        or config.quiz_difficulty != current["config"]["quiz_difficulty"]
    ):
        fail("Create a new plan to change the quiz format, concepts, or difficulty. This plan keeps its assigned questions.")
    if current["config"].get("quiz_session_policy") or saved_content_type(current["config"]) != "quiz":
        config = config.with_assigned_quiz()
    values = config.model_dump(mode="json", exclude_none=True)
    if values == current["config"]:
        return plan_response(current)
    if {k: v for k, v in values.items() if k != "reminders"} == {k: v for k, v in current["config"].items() if k != "reminders"}:
        return change_reminders(plan_id, user_id, config.reminders)
    if any(not session["items"] for session in current["sessions"]):
        try:
            job = study_creation_jobs.get(user_id, str(plan_id))
        except sqlite3.Error as error:
            storage_failure(error, "status", "study_creation")
        if job and job["stage"] not in {"failed", "completed"}:
            fail("Finish preparing the learning content before editing this schedule.", 409)
    if config.source_id != UUID(current["source_id"]):
        fail("Create a new plan to change the source material.")
    now = utc_now()
    slots = schedule(config, now, require_confirmation=True)
    history = [item for item in current["sessions"] if item["items"] and (
        datetime.fromisoformat(item["at"]) <= now
        or any(current["progress"].get(item["id"], {}).get(key) for key in ("answers", "reviewed", "completed"))
    )]
    # Keep future content for schedule-only changes and generate missing slots.
    fixed_quiz = (config.quiz_session_policy == "single_mcq"
                  and current["config"].get("quiz_session_policy") == "single_mcq")
    reusable = fixed_quiz or content_settings(values) == content_settings(current["config"])
    if not fixed_quiz and config.difficulty_locked and config.quiz_difficulty != "Mixed" and config.content_type == "quiz":
        reusable = reusable and all(item.get("difficulty") == config.quiz_difficulty
                                    for session in current["sessions"] if session not in history for item in session["items"])
    available = [item for item in current["sessions"]
                 if item["items"] and reusable and item["mode"] == config.content_type and item not in history]
    occupied = {datetime.fromisoformat(item["at"]) for item in history}
    zone = schedule_zone(config.timezone)
    from collections import Counter
    historical_days = Counter(instant.astimezone(zone).date() for instant in occupied)
    requested_days = Counter(instant.astimezone(zone).date() for instant, _ in slots if instant not in occupied)
    if any(historical_days[day] + count > config.frequency for day, count in requested_days.items()):
        fail("Existing sessions and the proposed schedule exceed this plan’s daily notification limit. Choose a later date or fewer available sessions.", 409)
    future, missing = [], []
    for instant, mode in slots:
        if instant in occupied:
            continue
        if available:
            item = available.pop(0)
            future.append({**item, "at": instant.isoformat(),
                           **({"original_at": item.get("original_at", item["at"])}
                              if fixed_quiz and item["at"] != instant.isoformat() else {})})
        else:
            missing.append((instant, mode))
    revision_id = uuid5(plan_id, str(current["revision"] + 1))
    if missing:
        source = row("study_sources", user_id, config.source_id)
        if source is None:
            fail("The original study source is unavailable.", 404)
        saved_quizzes = []
        if reusable and config.content_type == "quiz":
            saved_quizzes = [
                session for session in history
                if session["mode"] == "quiz"
                and session.get("quiz_type") == config.quiz_type
                and all(config.quiz_difficulty == "Mixed" or item.get("difficulty") == config.quiz_difficulty
                        for item in session["items"])
            ]
        future += generate_scheduled_content(user_id, revision_id, config, source["sections"], missing,
                                             previous_sessions=[*future, *saved_quizzes])
    validate_generated_schedule(future, config)
    all_sessions = sorted(history + future, key=lambda item: item["at"])
    retained_ids = {item["id"] for item in history}
    saved_progress = {key: value for key, value in current["progress"].items() if key in retained_ids}
    if config.reminders and not current["config"]["reminders"]:
        for session in history:
            if datetime.fromisoformat(session["at"]) <= now:
                sid = session["id"]
                saved_progress[sid] = {**saved_progress.get(sid, {}), "reminder_skipped": True}
    saved = update(current, {"config": values, "sessions": all_sessions, "progress": saved_progress})
    clear_schedule_draft(user_id, revision_id)
    return plan_response(saved)


@router.patch("/{plan_id}/reminders")
def change_reminders(plan_id: UUID, user_id: Owner, enabled: bool):
    current = plan(user_id, plan_id)
    if current["config"]["reminders"] == enabled:
        return plan_response(current)
    changes = {"config": {**current["config"], "reminders": enabled}}
    if enabled:
        now = utc_now()
        progress = {key: dict(value) for key, value in current["progress"].items()}
        for session in current["sessions"]:
            if datetime.fromisoformat(session["at"]) <= now:
                entry = progress.setdefault(session["id"], {})
                entry["reminder_skipped"] = True
        changes["progress"] = progress
    return plan_response(update(current, changes))


@router.patch("/{plan_id}/status")
def change_status(plan_id: UUID, request: PlanStatus, user_id: Owner):
    current = plan(user_id, plan_id)
    if request.status != current["status"]:
        now = utc_now()
        progress = {key: dict(value) for key, value in current["progress"].items()}
        future = [item for item in current["sessions"] if datetime.fromisoformat(item["at"]) > now
                  and not progress.get(item["id"], {}).get("completed")]
        if request.status == "active" and not future:
            fail("This plan has no future sessions. Edit the schedule to resume.")
        if request.status == "active" and not request.confirm_remaining:
            elapsed = sum(progress.get(item["id"], {}).get("delivery_status") == "paused"
                          and datetime.fromisoformat(item["at"]) <= now for item in current["sessions"])
            if elapsed:
                fail(f"{elapsed} paused sessions have elapsed. {len(future)} future sessions remain. Confirm the remaining schedule or edit the plan.", 409)
        for item in current["sessions"]:
            sid = item["id"]
            entry = progress.get(sid, {})
            if entry.get("completed"):
                continue
            if request.status in {"paused", "deleted"} and item in future:
                if entry.get("delivery_status") == "cancelled":
                    continue
                progress[sid] = {**entry, "delivery_status": "paused" if request.status == "paused" else "cancelled",
                                 "paused_at": now.isoformat()}
            elif request.status == "active" and item in future and entry.get("delivery_status") == "paused":
                progress[sid] = {key: value for key, value in entry.items()
                                 if key not in {"delivery_status", "paused_at"}}
        current = update(current, {"status": request.status, "progress": progress})
    return plan_response(current)


@router.delete("/{plan_id}/sessions/{session_id}")
def cancel_session(plan_id: UUID, session_id: UUID, user_id: Owner):
    current = plan(user_id, plan_id)
    session = locate(current, session_id)
    sid = session["id"]
    progress = {key: dict(value) for key, value in current["progress"].items()}
    entry = progress.get(sid, {})
    if entry.get("completed"):
        fail("Completed sessions cannot be cancelled.", 409)
    if entry.get("delivery_status") != "cancelled":
        progress[sid] = {
            **entry,
            "delivery_status": "cancelled",
            "cancelled_at": utc_now().isoformat(),
        }
        current = update(current, {"progress": progress})
    return plan_response(current)


def locate(data, session_id):
    session = next((item for item in data["sessions"] if item["id"] == str(session_id)), None)
    if session is None:
        fail("This study session is unavailable.", 404)
    return session


def reschedule_options(data, session, now, allowed=lambda _: True):
    if (data["status"] != "active" or event(data, session, now)["status"] == "completed"
            or any(not item["items"] for item in data["sessions"])):
        return []
    config = data["config"]
    zone = schedule_zone(config.get("timezone", "UTC"))
    start = max(date.fromisoformat(config["start_date"]), now.astimezone(zone).date())
    end = date.fromisoformat(config["end_date"])
    occupied = [datetime.fromisoformat(item["at"]) for item in data["sessions"] if item["id"] != session["id"]]
    interval = config["interval"]
    result = []
    for offset in range(max(0, (end - start).days + 1)):
        day = start + timedelta(days=offset)
        if day.isoweekday() not in config["weekdays"]:
            continue
        daily = [instant for instant in occupied if instant.astimezone(zone).date() == day]
        if len(daily) >= config["frequency"]:
            continue
        for minute in range(config["window_start"] + interval, config["window_end"] + 1, interval):
            instant = _local_instant(day, minute, zone)
            if (instant and instant > schedule_cutoff(now) and allowed(instant)
                    and all(abs(instant - other) >= timedelta(minutes=interval) for other in daily)):
                result.append(instant)
                if len(result) == 30:
                    return result
    return result


def policy_reschedule_options(data, session, now, reason=None):
    from collections import Counter
    preferences = delivery_preferences(data["user_id"])
    if not preferences["enabled"] or not data["config"]["reminders"]:
        return []
    zone = schedule_zone(preferences["timezone"])
    limit = preferences["daily_limit"]
    counts = Counter()
    if limit is not None:
        for plan_row in user_plans(data["user_id"]):
            if plan_row["status"] != "active" or not plan_row["config"]["reminders"]:
                continue
            for item in plan_row["sessions"]:
                instant = datetime.fromisoformat(item["at"])
                if item["id"] != session["id"] and instant > now and not plan_row["progress"].get(item["id"], {}).get("completed"):
                    counts[instant.astimezone(zone).date()] += 1
        for record in delivery_records(data["user_id"]).values():
            if record["state"] != "suppressed":
                counts[datetime.fromisoformat(record["attempted_at"]).astimezone(zone).date()] += 1
    def allowed(instant):
        local = instant.astimezone(zone)
        minute = local.hour * 60 + local.minute
        start, end = preferences["quiet_start"], preferences["quiet_end"]
        quiet = preferences["quiet_enabled"] and (start <= minute < end if start < end else minute >= start or minute < end)
        return (not quiet and not (reason == "daily_limit" and local.date() == now.astimezone(zone).date())
                and (limit is None or counts[local.date()] < limit))
    return reschedule_options(data, session, now, allowed)


def defer_restricted_session(data, session, reason):
    """Use free, valid original-period capacity only; otherwise retain the missed material."""
    try:
        current = plan(data["user_id"], data["id"])
        live = locate(current, session["id"])
        if live["at"] != session["at"] or current["status"] != "active":
            return
        now = utc_now()
        for instant in policy_reschedule_options(current, live, now, reason):
            updated_item = {**live, "at": instant.isoformat(), "original_at": live.get("original_at", live["at"])}
            progress = {**current["progress"], live["id"]: {**current["progress"].get(live["id"], {}), "delivery_status": "deferred", "delivery_reason": reason}}
            update(current, {"sessions": sorted([updated_item if item["id"] == live["id"] else item for item in current["sessions"]], key=lambda item: item["at"]), "progress": progress})
            return
    except Exception as error:
        logger.info("Study deferral retained original history: %s", type(error).__name__)


class RescheduleRequest(BaseModel):
    at: AwareDatetime


@router.get("/{plan_id}/sessions/{session_id}/reschedule")
def get_reschedule_options(plan_id: UUID, session_id: UUID, user_id: Owner):
    data = plan(user_id, plan_id)
    return [instant.isoformat() for instant in policy_reschedule_options(data, locate(data, session_id), utc_now())]


@router.post("/{plan_id}/sessions/{session_id}/reschedule")
def reschedule_session(plan_id: UUID, session_id: UUID, request: RescheduleRequest, user_id: Owner):
    data = plan(user_id, plan_id)
    session = locate(data, session_id)
    if request.at not in policy_reschedule_options(data, session, utc_now()):
        fail("That time no longer fits this plan. Choose another time or revise the schedule.", 409)
    progress = {key: dict(value) for key, value in data["progress"].items()}
    previous = progress.get(session["id"], {})
    progress[session["id"]] = {key: value for key, value in previous.items()
                               if key not in {"delivery_status", "delivery_reason", "paused_at", "notification_read", "notification_hidden"}}
    updated_session = {**session, "at": request.at.isoformat(), "original_at": session.get("original_at", session["at"])}
    updated = update(data, {"sessions": sorted([updated_session if item["id"] == session["id"] else item
                                                for item in data["sessions"]], key=lambda item: item["at"]),
                            "progress": progress})
    return session_response(updated, updated_session)


def session_response(data, session):
    progress = data["progress"].get(session["id"], {})
    items = [{key: value for key, value in item.items() if key not in {"learning_units", "learning_claims"}}
             for item in session["items"]]
    if session["mode"] == "quiz" and not progress.get("completed"):
        answers = progress.get("answers", {})
        items = [
            item if item["id"] in answers else
            {key: value for key, value in item.items() if key not in {"correct", "explanation", "evidence"}}
            for item in items
        ]
    return {**event(data, session, utc_now()), "items": items, "progress": progress}


@router.get("/{plan_id}/sessions/{session_id}")
def get_session(plan_id: UUID, session_id: UUID, user_id: Owner):
    data = plan(user_id, plan_id)
    session = locate(data, session_id)
    if not session["items"]:
        fail("Learning content is still being prepared. Check the study plan for its status.", 409)
    return session_response(data, session)


def save_session_progress(load, request, *, from_notification=False):
    for attempt in range(2):
        data, session = load()
        was_completed = data["progress"].get(session["id"], {}).get("completed")
        try:
            saved = record_progress(data, session, request, from_notification=from_notification)
        except HTTPException as error:
            if error.status_code != 409 or attempt:
                raise
            continue
        completed = saved["progress"].get(session["id"], {}).get("completed")
        return saved, session, bool(completed and not was_completed)


@router.put("/{plan_id}/sessions/{session_id}/progress")
def save_progress(plan_id: UUID, session_id: UUID, request: StudyProgress, user_id: Owner, tasks: BackgroundTasks,
                  single_answer: bool = False):
    def load():
        data = plan(user_id, plan_id)
        session = locate(data, session_id)
        if (session["mode"] == "quiz" and (single_answer or data["config"].get("quiz_session_policy") == "single_mcq")
                and not data["progress"].get(session["id"], {}).get("completed")):
            if datetime.fromisoformat(session["at"]) > utc_now():
                fail("This quiz is upcoming. Try again at its scheduled time.", 409)
            if data["progress"].get(session["id"], {}).get("delivery_status") == "cancelled":
                fail("This quiz session was cancelled.", 410)
        if single_answer and (
            session["mode"] != "quiz"
            or len(request.answers) != 1
            or request.reviewed
        ):
            fail("Submit an answer for one assigned quiz question.")
        return data, session

    saved, session, newly_completed = save_session_progress(load, request, from_notification=single_answer)
    if session["mode"] == "quiz" and newly_completed and not saved["config"].get("quiz_session_policy"):
        tasks.add_task(revise_future_material, user_id, plan_id)
    return session_response(saved, session)


@router.put("/{plan_id}/sessions/{session_id}/notification-progress", status_code=204)
def save_notification_progress(plan_id: UUID, session_id: UUID, request: StudyProgress, tasks: BackgroundTasks,
                               grant: Annotated[str, Header(alias="X-Study-Progress-Grant")] = "",
                               include_result: bool = False):
    saved, session, newly_completed = save_session_progress(
        lambda: active_notification(plan_id, session_id, grant), request, from_notification=True)
    if session["mode"] == "quiz" and newly_completed and not saved["config"].get("quiz_session_policy"):
        tasks.add_task(revise_future_material, saved["user_id"], plan_id)
    if include_result and session["mode"] == "quiz":
        answers = saved["progress"].get(session["id"], {}).get("answers", {})
        return JSONResponse({"answers": {item_id: answers[item_id]
                                         for item_id in request.answers if item_id in answers}})
    return Response(status_code=204)


def active_notification(plan_id, session_id, grant, *, purpose="progress"):
    user_id, due = study_notification_grants.verify(grant, plan_id, session_id, utc_now(), purpose=purpose)
    data = plan(user_id, plan_id)
    session = locate(data, session_id)
    if (not session["items"] or utc_now().timestamp() < datetime.fromisoformat(session["at"]).timestamp()
            or int(datetime.fromisoformat(session["at"]).timestamp()) != due
            or data["status"] != "active" or not data["config"]["reminders"]
            or data["progress"].get(session["id"], {}).get("reminder_skipped")
            or saved_content_type(data["config"]) != session["mode"]):
        fail("This study notification is no longer active.", 410)
    return data, session


def record_progress(data, session, request: StudyProgress, *, from_notification=False):
    if not session["items"]:
        fail("Learning content is still being prepared.", 409)
    session_id = session["id"]
    previous = data["progress"].get(session_id, {})
    if previous.get("completed"):
        return data
    item_ids = {item["id"] for item in session["items"]}
    if session["mode"] == "quiz":
        submitted = set(request.answers)
        if (not submitted or not submitted <= item_ids or request.reviewed
                or (not from_notification and submitted != item_ids)):
            fail("Answer every question before submitting.")
        for item in session["items"]:
            if item["id"] not in submitted:
                continue
            answers = request.answers[item["id"]]
            multiple = session.get("quiz_type", data["config"].get("quiz_type")) == "Multiple-Answer Multiple Choice"
            if (not answers or len(answers) != len(set(answers)) or (not multiple and len(answers) != 1)
                    or not set(answers) <= set(range(len(item["options"])))):
                fail("Select valid answer options.")
        # Preserve already accepted answers across notification and in-app retries.
        answers = {**request.answers, **previous.get("answers", {})}
        score = sum(set(answers.get(item["id"], [])) == set(item["correct"]) for item in session["items"])
        progress = {"completed": set(answers) == item_ids, "score": score, "answers": answers, "out_of": len(item_ids)}
    else:
        if not set(request.reviewed) <= item_ids or not request.reviewed or request.answers:
            fail("Review at least one item before saving.")
        reviewed = set(previous.get("reviewed", [])) | set(request.reviewed)
        progress = {"completed": reviewed == item_ids, "reviewed": sorted(reviewed)}
    if all(previous.get(key) == value for key, value in progress.items()):
        return data
    recorded = utc_now().isoformat()
    timestamps = dict(previous.get("item_recorded_at", {}))
    for item_id in progress.get("answers", progress.get("reviewed", [])):
        timestamps.setdefault(item_id, recorded)
    progress = {**previous, **progress, "recorded_at": recorded,
                "item_recorded_at": timestamps, "notification_read": True}
    return update(data, {"progress": {**data["progress"], session_id: progress}})
