from datetime import datetime, timedelta, timezone
from io import BytesIO
from types import SimpleNamespace
from uuid import uuid4
from zipfile import ZipFile

from fastapi import HTTPException
import pytest

from app.schemas.study_plan import StudyConfig
from app.services.study_coverage import covered_units, inventory
from app.services import extractor_service
from app.services.study_material import build_sessions, sections_from_text
from app.services.study_web_push import preview_material


LECTURE = (
    "Slide 1: Circuits\nDefinition: Electric current is the rate at which electric charge flows through a conductor.\n"
    "Slide 2: Circuits\nExample: This diagram uses green wires to make the labels easier to read.\n"
    "Slide 3: Circuits\nFormula: V = I × R relates voltage in volts, current in amperes, and resistance in ohms."
)


def config(topics):
    return StudyConfig(source_id=uuid4(), content_type="keyPoints", weekdays=[1], start_date="2032-01-05",
                       end_date="2032-01-05", timezone="UTC", window_start=540, window_end=600,
                       interval=10, frequency=3, topics=topics, reminders=True, key_point_count=1)


@pytest.mark.parametrize(("reminders", "quantity"), [(3, 1), (5, 1), (2, 2)])
def test_quiz_assigns_only_distinct_questions_to_each_reminder(monkeypatch, reminders, quantity):
    facts = [
        "Current is the rate of charge flowing through a conductor.",
        "Voltage measures the electrical potential difference between two points.",
        "Resistance opposes the flow of current through a material.",
        "Power measures the rate of electrical energy transfer.",
        "Capacitance measures a component's ability to store electrical charge.",
    ][:reminders * quantity]
    sections = sections_from_text("\n".join(
        f"Slide {i + 1}: Circuits\nDefinition: {fact}" for i, fact in enumerate(facts)))
    settings = config([section["id"] for section in sections]).model_copy(
        update={"content_type": "quiz", "quiz_count": quantity}).with_assigned_quiz()

    def generate(mode, quantity, sources, config, seen, *, learning_units, **kwargs):
        unit = learning_units[0]
        return [{"question": f"Which statement explains {unit.id}?", "reference": unit.reference,
                 "options": [unit.evidence, *(fact for fact in facts if fact != unit.evidence)][:3] + ["All units are identical."],
                 "correct": [0], "explanation": unit.evidence}]

    monkeypatch.setattr("app.services.study_material.generate_items", generate)
    namespace = uuid4()
    start = datetime(2032, 1, 5, 9, tzinfo=timezone.utc)
    slots = [(start + timedelta(minutes=i), "quiz") for i in range(reminders)]
    sessions = build_sessions(namespace, settings, sections, slots)
    first = sessions[0]
    again = build_sessions(namespace, settings, sections, slots,
                           first_session=first, fixed_sessions=[first], previous_sessions=[first])
    assert again == sessions
    assert all(len(session["items"]) == quantity for session in sessions)
    items = [item for session in sessions for item in session["items"]]
    assert len({item["question"] for item in items}) == len({item["id"] for item in items}) == reminders * quantity
    assert all(len(set(item["options"])) == 4 and len(item["correct"]) == 1 for item in items)
    with pytest.raises(HTTPException, match="distinct quiz questions"):
        build_sessions(namespace, settings, sections, slots + [(start + timedelta(minutes=reminders), "quiz")])


def test_inventory_repeated_titles_late_formula_and_verifiable_answer():
    units = inventory(sections_from_text(LECTURE))
    essentials = [unit for unit in units if unit.importance == "essential"]
    assert len(essentials) == 2
    assert essentials[0].concept == essentials[1].concept == "circuits"
    assert essentials[-1].reference.startswith("Slide 3")
    assert any(unit.importance == "supplementary" for unit in units)
    assert not covered_units("quiz", {"question": essentials[-1].evidence, "correct": [0],
                                     "options": ["Voltage"], "explanation": "This is correct."}, essentials)
    assert not covered_units("keyPoints", {"point": essentials[-1].evidence.replace("V = I × R", "I = V × R")}, essentials)


def test_small_schedule_rejects_silent_omission():
    text = ("Definition: Current is the rate of electric charge crossing a circuit point.\n"
            "Formula: V = I × R relates voltage in volts, current in amperes, and resistance in ohms.")
    sections = sections_from_text(text)
    with pytest.raises(HTTPException, match="at least 2"):
        build_sessions(uuid4(), config(["section-1"]), sections,
                       [(datetime(2032, 1, 5, 9, tzinfo=timezone.utc), "keyPoints")])


def test_summary_portion_can_cover_two_verified_essentials(monkeypatch):
    sections = sections_from_text("Definition: Current is the rate of electric charge crossing a circuit point.\n"
                                  "Formula: V = I × R relates voltage in volts, current in amperes, and resistance in ohms.")
    settings = config(["section-1"]).model_copy(update={"content_type": "summary", "summary_length": "Short"})

    def generate(mode, quantity, sources, config, seen, *, learning_units=(), **kwargs):
        assert mode == "summary"
        assert len(learning_units) == 2
        return [{"title": "Circuits", "reference": sources[0]["label"],
                 "paragraphs": [unit.evidence for unit in learning_units]}]

    monkeypatch.setattr("app.services.study_material.generate_items", generate)
    sessions = build_sessions(uuid4(), settings, sections,
                              [(datetime(2032, 1, 5, 9, tzinfo=timezone.utc), "summary")])
    assert len(sessions) == 1
    assert len(sessions[0]["items"][0]["learning_units"]) == 2


def test_targeted_generation_only_for_missing_selected_material(monkeypatch):
    sections = sections_from_text(LECTURE)
    calls = []

    def generator(mode, quantity, sources, settings, seen, *, learning_units=(), **unused):
        assert len(learning_units) == 1
        calls.extend(unit.section for unit in learning_units)
        return [{"point": unit.evidence, "reference": sources[0]["label"]} for unit in learning_units]

    monkeypatch.setattr("app.services.study_material.generate_items", generator)
    start = datetime(2032, 1, 5, 9, tzinfo=timezone.utc)
    slots = [(start, "keyPoints"), (start + timedelta(minutes=20), "keyPoints")]
    prior = {"mode": "keyPoints", "items": [{"point": inventory(sections)[0].evidence,
                                              "reference": sections[0]["label"]}]}
    sessions = build_sessions(uuid4(), config(["section-1", "section-3"]), sections, slots, [prior])
    assert calls == ["section-3"]
    assert all(session["items"][0]["learning_units"] for session in sessions)
    assert "V = I" in sessions[-1]["items"][0]["point"]
    assert all("green" not in session["items"][0]["point"] for session in sessions)


def test_summary_preview_shows_essential_paragraph_and_preserves_partial_guard():
    formula = "V = I × R relates voltage in volts, current in amperes, and resistance in ohms."
    session = {"id": str(uuid4()), "mode": "summary", "at": "2032-01-05T10:00:00+00:00",
               "items": [{"id": str(uuid4()), "title": "Circuits", "paragraphs": ["A general introduction.", formula],
                          "learning_claims": [formula]}]}
    owner = str(uuid4())
    plan = {"id": str(uuid4()), "source_id": str(uuid4()), "status": "active", "title": "Circuits",
            "config": {"timezone": "UTC", "content_type": "summary", "reminders": True}, "progress": {}}
    payload = preview_material(plan, session, {"owner": owner, "revision": str(uuid4())}, test=True)
    assert payload["items"][0]["paragraphs"][0] == formula
    assert not payload["completePreview"] and payload["grant"] is None


def test_study_pdf_retains_original_page_numbers_after_unreadable_page(monkeypatch):
    pages = [SimpleNamespace(extract_text=lambda text=text: text) for text in (
        "The first lecture page gives context for several connected circuit topics and common electrical measuring instruments.",
        "",
        "Formula: V = I × R relates voltage in volts, current in amperes, and resistance in ohms.",
    )]
    monkeypatch.setattr(extractor_service, "PdfReader", lambda _: SimpleNamespace(pages=pages, metadata=None))
    text, _ = extractor_service.TextExtractorService.extract_from_pdf(b"", preserve_pages=True)
    sections = sections_from_text(text)
    assert [s["label"].split(" · ")[0] for s in sections] == ["Page 1", "Page 3"]
    assert any(unit.importance == "essential" and unit.reference.startswith("Page 3") for unit in inventory(sections))


def test_study_word_layout_keeps_headings_tables_and_equation_tokens():
    part = BytesIO()
    with ZipFile(part, "w") as archive:
        archive.writestr("word/document.xml", '''
          <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"
                      xmlns:m="http://schemas.openxmlformats.org/officeDocument/2006/math"><w:body>
          <w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:t>Resistance</w:t></w:r></w:p>
          <w:p><w:r><w:t>Formula: </w:t></w:r><m:oMath><m:r><m:t>V = I × R</m:t></m:r></m:oMath>
          <w:r><w:t> relates voltage in volts, current in amperes, and resistance in ohms.</w:t></w:r></w:p>
          <w:tbl><w:tr><w:tc><w:p><w:r><w:t>Series components share current.</w:t></w:r></w:p></w:tc>
          <w:tc><w:p><w:r><w:t>Parallel branches share the same voltage as each other.</w:t></w:r></w:p></w:tc>
          </w:tr></w:tbl></w:body></w:document>''')
    text, _ = extractor_service.TextExtractorService.extract_from_docx(part.getvalue(), "lecture.docx",
                                                                        preserve_structure=True)
    assert "Heading: Resistance" in text
    assert "Formula: V = I × R" in text
    assert "current. | Parallel" in text


def test_summary_combines_adjacent_substantive_sections(monkeypatch):
    sections = sections_from_text(LECTURE)
    settings = config([section["id"] for section in sections]).model_copy(update={"content_type": "summary"})

    def generate(mode, quantity, sources, config, seen, *, learning_units=(), **kwargs):
        assert len(learning_units) == 2
        return [{"title": "Circuits", "reference": sources[0]["label"],
                 "paragraphs": [unit.evidence for unit in learning_units]}]

    monkeypatch.setattr("app.services.study_material.generate_items", generate)
    sessions = build_sessions(uuid4(), settings, sections,
                              [(datetime(2032, 1, 5, 9, tzinfo=timezone.utc), "summary")])
    item = sessions[0]["items"][0]
    assert len(item["learning_units"]) == 2
    assert "Slide 1" in item["reference"] and "Slide 3" in item["reference"]
    assert any("V = I" in paragraph for paragraph in item["paragraphs"])


@pytest.mark.parametrize("mode", ["quiz", "flashcards", "summary", "keyPoints"])
def test_shared_bank_reuses_distinct_source_items_across_thirty_reminders(monkeypatch, mode):
    facts = ["Electric current is the rate of charge flowing through a conductor.",
             "Voltage measures the electrical potential difference between two points.",
             "Resistance opposes the flow of electric current through a material.",
             "Power measures the rate at which electrical energy is transferred.",
             "Capacitance measures the ability to store electric charge."]
    sections = sections_from_text("\n".join(f"Slide {i+1}: Circuit concept\nDefinition: {fact}" for i, fact in enumerate(facts)))
    quantity = 1 if mode == "summary" else 5
    settings = config([section["id"] for section in sections]).model_copy(update={"content_type": mode, "quiz_count": quantity, "flashcard_count": quantity, "key_point_count": quantity})
    calls = []
    def generate(mode, quantity, sources, config, seen, *, learning_units=(), **kwargs):
        calls.append(quantity)
        unit = learning_units[0]
        fields = {"quiz": {"question": f"Explain {unit.id}?", "options": [unit.evidence, "Other A", "Other B", "Other C"], "correct": [0], "explanation": unit.evidence},
                  "flashcards": {"front": f"Explain {unit.id}?", "back": unit.evidence},
                  "summary": {"title": unit.concept, "paragraphs": [u.evidence for u in learning_units]},
                  "keyPoints": {"point": unit.evidence}}[mode]
        return [{"reference": sources[0]["label"], **fields}]
    monkeypatch.setattr("app.services.study_material.generate_items", generate)
    start = datetime(2032, 1, 5, 9, tzinfo=timezone.utc)
    slots = [(start + timedelta(minutes=10*i), mode) for i in range(30)]
    sessions = build_sessions(uuid4(), settings, sections, slots)
    assert len(sessions) == 30 and all(len(item["items"]) == quantity for item in sessions)
    assert [item["at"] for item in sessions] == [stamp.isoformat() for stamp, _ in slots]
    assert sum(calls) <= 5
    assert {u.id for u in inventory(sections)} <= {key for session in sessions for item in session["items"] for key in item["learning_units"]}
    if mode != "summary":
        with pytest.raises(HTTPException, match="distinct items per reminder"):
            build_sessions(uuid4(), settings.model_copy(update={"quiz_count": 6, "flashcard_count": 6, "key_point_count": 6}), sections, slots)
