"""Owner-scoped, document-grounded practice without creating notification plans."""
import re
from datetime import datetime, timezone
from time import monotonic
from types import SimpleNamespace
from typing import Literal
from uuid import UUID, uuid4, uuid5

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field, AwareDatetime
from postgrest.exceptions import APIError

from app.api.v1.endpoints.study_plans import Owner, database, storage_failure
from app.services.study_coverage import inventory, partition_sections
from app.services.study_material import generate_items

router = APIRouter()


def run(query):
    try:
        return query.execute().data or []
    except Exception as error:
        storage_failure(error, "practice", "learning_practice")


def source(owner, document_id):
    rows = run(database().table("documents").select("id,title,extracted_text")
               .eq("user_id", owner).eq("id", str(document_id)))
    if not rows:
        raise HTTPException(404, "Document not found.")
    document = rows[0]
    sections = partition_sections(document.get("extracted_text") or "")
    if not sections or not inventory(sections):
        raise HTTPException(422, "This document does not contain enough readable study material.")
    return document, sections


def concepts(sections):
    units = inventory(sections)
    result = []
    for section in sections:
        relevant = [unit for unit in units if unit.section == section["id"]]
        if not relevant:
            continue
        ranked = sorted(relevant, key=lambda unit: ("essential", "supporting", "supplementary").index(unit.importance))
        reference = section["label"].split(" · ")[0]
        page = re.match(r"(?:Page|Slide) (\d+)", reference)
        title = re.sub(r"^(?:Page|Slide) \d+\s*:?\s*|^Heading:\s*", "", reference).strip()
        result.append({"id": section["id"], "title": title or section["label"],
                       "explanation": "\n\n".join(unit.evidence for unit in ranked[:4]),
                       "importance": "high" if ranked[0].importance == "essential" else "medium" if ranked[0].importance == "supporting" else "low",
                       "source_page": int(page[1]) if page else None, "category": reference})
    return result


@router.get("/documents/{document_id}/concepts")
def read_concepts(document_id: UUID, owner: Owner):
    _, sections = source(owner, document_id)
    return concepts(sections)


class QuizRequest(BaseModel):
    count: int = Field(ge=1, le=50)
    difficulty: Literal["Easy", "Medium", "Hard", "Mixed"]
    concepts: list[str] = Field(default_factory=list, max_length=128)
    request_id: UUID | None = None


def generate(mode, count, sections, difficulty="Mixed"):
    units = inventory(sections)
    ranked = sorted(units, key=lambda unit: ("essential", "supporting", "supplementary").index(unit.importance))
    config = SimpleNamespace(quiz_type="Single-Answer Multiple Choice", quiz_difficulty=difficulty)
    items, seen = [], []
    deadline = monotonic() + 120
    while len(items) < count:
        size = min(8, count - len(items))
        batch = generate_items(mode, size, sections, config, seen, deadline=deadline,
                               learning_units=ranked[len(items):len(items) + size])
        items.extend({**item, "id": str(uuid4())} for item in batch)
    return items


def practice(owner, identifier, mode):
    rows = run(database().table("learning_practice").select("*").eq("id", str(identifier))
               .eq("user_id", owner).eq("mode", mode))
    return rows[0] if rows else None


def create(owner, document, mode, items, identifier):
    record = {"id": str(identifier), "user_id": owner, "document_id": document["id"],
              "title": document["title"], "mode": mode, "items": items}
    try:
        rows = database().table("learning_practice").insert(record).execute().data
        return rows[0]
    except APIError as error:
        if error.code == "23505":
            existing = practice(owner, identifier, mode)
            if existing:
                return existing
        storage_failure(error, "create", "learning_practice")


def update(owner, existing, progress):
    rows = run(database().table("learning_practice").update({"progress": progress, "revision": existing["revision"] + 1})
               .eq("id", existing["id"]).eq("user_id", owner).eq("revision", existing["revision"]))
    if not rows:
        raise HTTPException(409, "Practice changed on another request. Reopen the session and retry.")
    return rows[0]


@router.post("/documents/{document_id}/quiz", status_code=201)
def new_quiz(document_id: UUID, request: QuizRequest, owner: Owner):
    signature = f"quiz/{document_id}/{request.request_id}/{request.count}/{request.difficulty}/{','.join(sorted(request.concepts))}"
    identifier = uuid5(UUID(owner), signature) if request.request_id else uuid4()
    existing = practice(owner, identifier, "quiz")
    if existing:
        return existing
    document, sections = source(owner, document_id)
    if request.concepts:
        selected = set(request.concepts)
        selected_ids = {item["id"] for item in concepts(sections) if item["id"] in selected or item["title"] in selected}
        if not selected_ids:
            raise HTTPException(422, "Select concepts from this document.")
        sections = [section for section in sections if section["id"] in selected_ids]
    items = generate("quiz", request.count, sections, request.difficulty)
    return create(owner, document, "quiz", items, identifier)


@router.get("/quiz/{identifier}")
def get_quiz(identifier: UUID, owner: Owner):
    record = practice(owner, identifier, "quiz")
    if not record:
        raise HTTPException(404, "Quiz session not found.")
    return record


class QuizProgress(BaseModel):
    answers: dict[int, int | None] = Field(default_factory=dict, max_length=50)
    index: int = Field(ge=0)
    elapsed: int = Field(ge=0, le=31_536_000)
    submitted: bool


@router.put("/quiz/{identifier}")
def save_quiz(identifier: UUID, request: QuizProgress, owner: Owner):
    record = get_quiz(identifier, owner)
    old = record["progress"]
    if old.get("submitted"):
        if request.submitted:
            return record
        raise HTTPException(409, "This attempt is already complete.")
    items = record["items"]
    if request.index >= len(items) or any(i < 0 or i >= len(items) or (answer is not None and not 0 <= answer < len(items[i]["options"])) for i, answer in request.answers.items()):
        raise HTTPException(422, "Invalid quiz answer or question index.")
    progress = {**old, **request.model_dump(mode="json")}
    if request.submitted:
        progress["completed_at"] = datetime.now(timezone.utc).isoformat()
    return update(owner, record, progress)


@router.post("/quiz/{identifier}/retry")
def retry_quiz(identifier: UUID, owner: Owner):
    record = get_quiz(identifier, owner)
    previous = record["progress"]
    history = previous.get("history", [])
    if previous.get("submitted"):
        history = [*history, {key: value for key, value in previous.items() if key != "history"}]
    return update(owner, record, {"history": history, "started_at": datetime.now(timezone.utc).isoformat()})


@router.post("/documents/{document_id}/flashcards")
def deck(document_id: UUID, owner: Owner):
    document, sections = source(owner, document_id)
    identifier = uuid5(UUID(owner), f"flashcards/{document_id}")
    existing = practice(owner, identifier, "flashcards")
    if existing:
        return existing
    count = min(10, len(inventory(sections)))
    return create(owner, document, "flashcards", generate("flashcards", count, sections), identifier)


@router.get("/flashcards")
def list_decks(owner: Owner):
    return run(database().table("learning_practice").select("*").eq("user_id", owner).eq("mode", "flashcards"))


class CardProgress(BaseModel):
    interval_days: int = Field(ge=1, le=36500)
    repetition_count: int = Field(ge=0, le=100000)
    ease_factor: float = Field(ge=1.3, le=10)
    next_review_date: AwareDatetime


@router.put("/flashcards/{identifier}/{card_id}")
def save_card(identifier: UUID, card_id: UUID, request: CardProgress, owner: Owner):
    record = practice(owner, identifier, "flashcards")
    if not record or str(card_id) not in {item["id"] for item in record["items"]}:
        raise HTTPException(404, "Flashcard not found.")
    progress = record["progress"]
    progress[str(card_id)] = {**progress.get(str(card_id), {}), **request.model_dump(mode="json")}
    return update(owner, record, progress)


@router.post("/flashcards/{identifier}/{card_id}/bookmark")
def bookmark_card(identifier: UUID, card_id: UUID, owner: Owner):
    record = practice(owner, identifier, "flashcards")
    if not record or str(card_id) not in {item["id"] for item in record["items"]}:
        raise HTTPException(404, "Flashcard not found.")
    progress = record["progress"]
    old = progress.get(str(card_id), {})
    progress[str(card_id)] = {**old, "bookmarked": not old.get("bookmarked", False)}
    return update(owner, record, progress)
