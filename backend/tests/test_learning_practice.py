from uuid import uuid4

import pytest
from fastapi import HTTPException

from app.api.v1.endpoints import learning_practice as practice
from app.services.study_material import item_fingerprint, extractive_recovery
from app.schemas.study_plan import StudyConfig
from app.services.study_coverage import inventory, partition_sections, covered_units
from app.api.v1.endpoints.documents import shingles, verified_answer, DocumentAnswer, AnswerEvidence


def test_concepts_include_later_sections_and_are_extractive():
    text = ("Slide 1: Current\nDefinition: Electric current is rate of flow of electric charge.\n"
            "Slide 2: Resistance\nFormula: V = I × R relates voltage, current and resistance.")
    result = practice.concepts(partition_sections(text))
    assert [c["source_page"] for c in result] == [1, 2]
    assert all(c["importance"] == "high" for c in result)
    assert all(c["explanation"] in text for c in result)


def test_summary_deduplication_compares_teaching_material_and_accepts_equivalent_math():
    left = {"title": "Circuits", "paragraphs": ["Current flows through conductors."]}
    right = {"title": "Circuits", "paragraphs": ["Resistance limits electric current."]}
    assert item_fingerprint("summary", left) != item_fingerprint("summary", right)
    assert item_fingerprint("summary", left) == item_fingerprint("summary", {**left, "title": "New heading"})
    units = inventory(partition_sections("Formula: V = I × R relates voltage, current and resistance."))
    assert covered_units("summary", {"paragraphs": ["V = I * R relates voltage, current and resistance."]}, units)


def test_extractive_recovery_keeps_actual_evidence_and_does_not_invent_quiz():
    text = "Definition: Electric current is the rate of flow of electric charge. Formula: V = I × R relates voltage, current and resistance."
    sections = partition_sections(text)
    config = StudyConfig(
        source_id=uuid4(), content_type="quiz", weekdays=[1],
        start_date="2032-02-23", end_date="2032-02-23", timezone="UTC",
        window_start=600, window_end=720, interval=30, frequency=1,
        reminders=False, topics=["Electric current"], summary_length="Short",
    )
    units = inventory(sections)
    cards = extractive_recovery("flashcards", 2, sections, config, [], units)
    assert len(cards) == 2
    assert all(item["back"] in text and item["generation_method"] == "source_extract" for item in cards)
    assert all(item["back"] not in item["front"] for item in cards)
    revision = extractive_recovery("summary", 1, sections, config, [], units)
    assert len(revision) == 1 and len(revision[0]["paragraphs"]) == 2
    assert set(covered_units("summary", revision[0], units)) == {unit.id for unit in units}
    assert not extractive_recovery("quiz", 1, sections, config, [], units)


def test_quiz_progress_rejects_invalid_answers_and_persists_completion(monkeypatch):
    owner, identifier = str(uuid4()), uuid4()
    row = {"id": str(identifier), "items": [{"options": ["A", "B", "C", "D"], "correct": [0]}], "progress": {}, "revision": 0}
    monkeypatch.setattr(practice, "get_quiz", lambda key, identity: row if key == identifier and identity == owner else None)
    monkeypatch.setattr(practice, "update", lambda identity, existing, progress: {**existing, "progress": progress})
    with pytest.raises(HTTPException) as rejected:
        practice.save_quiz(identifier, practice.QuizProgress(answers={0: 4}, index=0, elapsed=1, submitted=True), owner)
    assert rejected.value.status_code == 422
    completed = practice.save_quiz(identifier, practice.QuizProgress(answers={0: 0}, index=0, elapsed=1, submitted=True), owner)
    assert completed["progress"]["submitted"]
    assert completed["progress"]["completed_at"]


def test_quiz_not_found_for_another_owner(monkeypatch):
    owner = str(uuid4())
    monkeypatch.setattr(practice, "practice", lambda identity, key, mode: {"id": str(key)} if identity == owner else None)
    assert practice.get_quiz(uuid4(), owner)
    with pytest.raises(HTTPException) as rejected:
        practice.get_quiz(uuid4(), str(uuid4()))
    assert rejected.value.status_code == 404


def test_quiz_retry_reuses_existing_request_without_regenerating(monkeypatch):
    owner, document_id, request_id = str(uuid4()), uuid4(), uuid4()
    calls = []
    def existing(identity, key, mode):
        calls.append((identity, key, mode))
        return {"id": str(key)}
    monkeypatch.setattr(practice, "practice", existing)
    monkeypatch.setattr(practice, "generate", lambda *args, **kwargs: pytest.fail("Should reuse persisted quiz"))
    request = practice.QuizRequest(count=5, difficulty="Mixed", request_id=request_id)
    first = practice.new_quiz(document_id, request, owner)
    assert practice.new_quiz(document_id, request, owner) == first
    assert calls[0] == calls[1]
    assert practice.new_quiz(document_id, request.model_copy(update={"count": 10}), owner) != first


def test_library_similarity_uses_exact_normalized_five_word_sequences():
    original = shingles("Current flows through the electric circuit when the voltage increases.")
    copied = shingles("CURRENT flows through the electric circuit, when the voltage increases!")
    unrelated = shingles("A solar eclipse occurs when the moon obstructs sunlight.")
    assert original == copied
    assert not original.intersection(unrelated)
    assert not shingles("Only three words")


def test_document_answer_rejects_unverified_citations_and_unrelated_prose():
    text = "Electric current is the rate of flow of charge through a conductor."
    sections = partition_sections(text)
    wrong = DocumentAnswer(answer="The moon is made of cheese.", evidence=[AnswerEvidence(section_id="section-1", quote="There is no such quotation in this document.")])
    assert verified_answer(wrong, sections)["evidence"] == []
    wrong.evidence = [AnswerEvidence(section_id="section-1", quote=text)]
    assert "moon" not in verified_answer(wrong, sections)["answer"]
    right = DocumentAnswer(answer=text, evidence=wrong.evidence)
    assert verified_answer(right, sections)["answer"] == text
