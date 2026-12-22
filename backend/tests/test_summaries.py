import io
from zipfile import ZipFile
import pytest
from fastapi.testclient import TestClient
from pptx import Presentation
from pypdf import PdfWriter
from app.core.security import get_current_user
from app.main import app
from app.services.extractor_service import extractor_service
from app.services.summarizer_service import summarizer_service

client = TestClient(app)


def test_docx_multipart_and_regeneration_from_original(monkeypatch):
    source = " ".join(f"Review item {index} explains cellular respiration." for index in range(8))
    document = io.BytesIO()
    with ZipFile(document, "w") as archive:
        archive.writestr(
            "word/document.xml",
            '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
            f"<w:body><w:p><w:r><w:t>{source}</w:t></w:r></w:p></w:body></w:document>",
        )

    from app.schemas.summary import DefinitionItem, SummarySchema

    def generate(**kwargs):
        assert kwargs["text"] == source
        assert kwargs["length"] == "short"
        assert kwargs["focus_areas"] == ["key_definitions"]
        return SummarySchema(
            title="Cellular respiration",
            overview="Cells release energy from nutrients.",
            key_points=["Respiration releases energy."],
            definitions=[DefinitionItem(term="Respiration", definition="Energy release in cells.")],
            focus_areas=["key_definitions"],
        )

    monkeypatch.setattr(summarizer_service, "generate_summary", generate)
    options = {"length": "short", "focus_areas": '["key_definitions"]'}
    response = client.post(
        "/api/v1/summaries/generate",
        data=options,
        files={"file": ("notes.docx", document.getvalue())},
    )
    assert response.status_code == 200
    result = response.json()
    assert result["id"] != result["document_id"]
    assert client.get(f'/api/v1/summaries/{result["id"]}').json() == result
    regenerated = client.post(
        "/api/v1/summaries/generate",
        data={**options, "source_summary_id": result["id"]},
    )
    assert regenerated.status_code == 200
    assert regenerated.json()["id"] != result["id"]
    assert regenerated.json()["document_id"] == result["document_id"]


def test_pptx_summary_handoff_keeps_original_slides(monkeypatch):
    from app.api.v1.endpoints import study_plans
    from app.schemas.summary import SummarySchema

    presentation = Presentation()
    for heading, body in [
        ("Network foundations", "A network connects devices using communication protocols. Routers forward packets between separate networks using destination addresses."),
        ("Transport reliability", "Transmission Control Protocol retransmits missing segments. Acknowledgements and sequence numbers help receivers reconstruct the original data stream."),
        ("Access control", "Authentication establishes an identity and authorization determines permitted operations. Least privilege limits access to resources required for a task."),
    ]:
        slide = presentation.slides.add_slide(presentation.slide_layouts[1])
        slide.shapes.title.text = heading
        slide.placeholders[1].text = body
    document = io.BytesIO()
    presentation.save(document)
    monkeypatch.setattr(summarizer_service, "generate_summary", lambda **kwargs: SummarySchema(
        title="Network overview", overview="Networks connect devices.", key_points=["Devices communicate."]
    ))
    summary = client.post("/api/v1/summaries/generate", data={"length": "short"},
                          files={"file": ("network.pptx", document.getvalue())})
    assert summary.status_code == 200, summary.text
    result = summary.json()
    saved = {}
    monkeypatch.setattr(study_plans, "row", lambda *args: None)
    def insert(table, payload):
        assert table == "study_sources"
        saved.update(payload)
        return [payload]
    monkeypatch.setattr(study_plans, "insert", insert)
    app.dependency_overrides[study_plans.owner] = lambda: MOCK_USER["id"]
    response = client.post("/api/v1/study-plans/sources", data={
        "document_id": result["document_id"], "summary_id": result["id"],
    })
    assert response.status_code == 200, response.text
    assert response.json()["id"] == result["document_id"]
    assert response.json()["title"] == "network.pptx"
    assert len(saved["sections"]) == 3
    original = "\n".join(section["text"] for section in saved["sections"])
    assert "retransmits missing segments" in original
    assert "Least privilege limits access" in original
    assert result["overview"] not in original


@pytest.mark.parametrize(
    ("name", "detail"),
    [
        ("invalid.docx", "Unable to read this Word document"),
        ("legacy.doc", "Legacy .doc and .ppt files are unsupported"),
        ("legacy.ppt", "Legacy .doc and .ppt files are unsupported"),
    ],
)
def test_word_and_powerpoint_upload_errors(name, detail):
    response = client.post(
        "/api/v1/summaries/generate",
        files={"file": (name, b"not a valid document")},
    )
    assert response.status_code == 400
    assert detail in response.json()["detail"]

MOCK_USER = {
    "id": "test-user-123",
    "sub": "test-user-123",
    "email": "testuser@example.com",
    "user_metadata": {"full_name": "Test User"},
}


@pytest.fixture(autouse=True)
def override_auth():
    app.dependency_overrides[get_current_user] = lambda: MOCK_USER
    yield
    app.dependency_overrides.clear()


# ==============================================================================
# 1. Text Extractor Unit Tests
# ==============================================================================

def test_extract_from_raw_text_success_and_guard():
    # Long text (>= 30 words)
    sample_text = (
        "Cellular respiration is a set of metabolic reactions and processes that take place in the "
        "cells of organisms to convert biochemical energy from nutrients into adenosine triphosphate, "
        "and then release waste products. The reactions involved in respiration are catabolic reactions, "
        "which break large molecules into smaller ones, releasing energy because weak high-energy bonds, "
        "in particular in molecular oxygen, are replaced by stronger bonds in the products."
    )
    cleaned, title = extractor_service.extract_from_raw_text(sample_text)
    assert len(cleaned.split()) >= 30
    assert "Cellular respiration" in title

    # Short text (< 30 words) raises 400
    with pytest.raises(Exception) as excinfo:
        extractor_service.extract_from_raw_text("Too short to summarize properly.")
    assert "at least 30 words" in str(excinfo.value.detail)


def test_extract_from_txt_bytes():
    sample_content = (
        "Photosynthesis is a biological process used by many cellular organisms to convert light energy "
        "into chemical energy. This chemical energy is stored in carbohydrate molecules, such as sugars, "
        "which are synthesized from carbon dioxide and water. In most cases, oxygen is released as a waste "
        "product. Most plants, algae, and cyanobacteria perform photosynthesis; such organisms are called "
        "photoautotrophs. It is largely responsible for producing and maintaining the oxygen content."
    ).encode("utf-8")

    text, title = extractor_service.extract_from_txt(sample_content, "biology_chapter1.txt")
    assert title == "biology_chapter1"
    assert "Photosynthesis" in text
    assert len(text.split()) >= 30


def test_extract_from_pptx_slides():
    prs = Presentation()
    # Slide 1: Title and bullets
    slide_layout = prs.slide_layouts[1]  # Title and Content
    slide1 = prs.slides.add_slide(slide_layout)
    slide1.shapes.title.text = "Introduction to Neural Networks"
    content_shape = slide1.shapes.placeholders[1]
    tf = content_shape.text_frame
    tf.text = "Artificial neural networks are computational models inspired by biological neural brains."
    p2 = tf.add_paragraph()
    p2.text = "They consist of connected units or nodes called artificial neurons that process signals."

    # Add speaker notes
    notes_slide = slide1.notes_slide
    notes_slide.notes_text_frame.text = "Remember to emphasize backpropagation and weight optimization mechanisms."

    # Slide 2: Additional context to satisfy 30-word minimum
    slide2 = prs.slides.add_slide(slide_layout)
    slide2.shapes.title.text = "Deep Learning Architectures"
    tf2 = slide2.shapes.placeholders[1].text_frame
    tf2.text = "Convolutional neural networks excel at spatial image recognition and computer vision tasks."
    p3 = tf2.add_paragraph()
    p3.text = "Recurrent neural networks and transformers process sequential natural language information efficiently."

    buf = io.BytesIO()
    prs.save(buf)
    pptx_bytes = buf.getvalue()

    text, title = extractor_service.extract_from_pptx(pptx_bytes, "lecture_ai.pptx")
    assert "Slide 1: Introduction to Neural Networks" in text
    assert "Speaker Notes: Remember to emphasize" in text
    assert "Slide 2: Deep Learning Architectures" in text
    assert len(text.split()) >= 30


def test_extract_from_pdf_pages():
    writer = PdfWriter()
    page_text = (
        "Quantum mechanics is a fundamental theory in physics that describes the physical properties of nature "
        "at the scale of atoms and subatomic particles. It is the foundation of all quantum physics including "
        "quantum chemistry, quantum field theory, quantum technology, and quantum information science. "
        "Classical physics cannot explain many phenomena such as black-body radiation and the stability of electrons."
    )
    writer.add_blank_page(width=300, height=300)
    # Write sample text via annotation or stream
    buf = io.BytesIO()
    writer.write(buf)
    pdf_bytes = buf.getvalue()

    # Empty blank page PDF should raise 400 with clear message
    with pytest.raises(Exception) as excinfo:
        extractor_service.extract_from_pdf(pdf_bytes, "empty_scan.pdf")
    assert "No readable text found" in str(excinfo.value.detail)


# ==============================================================================
# 2. Endpoints Integration Tests (/api/v1/summaries)
# ==============================================================================

def test_generate_summary_unauthorized_when_not_logged_in():
    app.dependency_overrides.clear()
    resp = client.post("/api/v1/summaries/generate")
    assert resp.status_code == 401


def test_generate_summary_rejects_empty_inputs():
    resp = client.post("/api/v1/summaries/generate", data={})
    assert resp.status_code == 400
    assert "Please provide an uploaded document" in resp.json()["detail"]


def _fixture_generation(monkeypatch, *, title, overview, points, definitions=()):
    """Exercise generation and API persistence with a deterministic, source-checked provider response."""
    from unittest.mock import MagicMock
    from app.schemas.summary import DefinitionItem, SummarySchema
    provider = MagicMock()
    provider.models.generate_content.return_value.parsed = SummarySchema(
        title=title, overview=overview, key_points=points,
        definitions=[DefinitionItem(term=term, definition=definition) for term, definition in definitions],
    )
    monkeypatch.setattr(summarizer_service, "_client", provider)


def test_generate_summary_short_mode(monkeypatch):
    sample_text = (
        "The mitochondria is an organelle found in large numbers in most cells, in which the biochemical "
        "processes of respiration and energy production occur. It has a double membrane, the inner layer being "
        "folded inward to form layers known as cristae. Mitochondria are often called the powerhouses of the cell "
        "because they generate most of the chemical energy needed to power the cell's biochemical reactions, stored as ATP."
    )
    _fixture_generation(monkeypatch, title="Mitochondria", overview="Mitochondria are organelles that produce cellular energy stored as ATP.",
                        points=["The inner mitochondrial membrane folds into cristae."],
                        definitions=[("Cristae", "Folds of the inner mitochondrial membrane.")])

    resp = client.post(
        "/api/v1/summaries/generate",
        data={
            "raw_text": sample_text,
            "length": "short",
            "focus_areas": '["key_definitions"]',
        },
    )
    assert resp.status_code == 200
    data = resp.json()
    assert data["id"] is not None
    assert data["length_mode"] == "short"
    assert data["source_type"] == "pasted_text"
    assert len(data["overview"]) > 0
    assert len(data["key_points"]) >= 1
    assert len(data["definitions"]) >= 1


def test_generate_summary_medium_and_lengthy_modes(monkeypatch):
    sample_text = (
        "Machine learning is a field of study in artificial intelligence concerned with the development and study "
        "of statistical algorithms that can learn from data and generalize to unseen data, and thus perform tasks "
        "without explicit instructions. Supervised learning algorithms build a mathematical model of a set of data "
        "that contains both the inputs and the desired outputs. Unsupervised learning algorithms take a set of data "
        "that contains only inputs, and find structure in the data, like grouping or clustering of data points."
    )
    _fixture_generation(monkeypatch, title="Machine learning", overview="Statistical algorithms learn from data and generalize to unseen data.",
                        points=["Supervised learning has inputs and desired outputs.", "Unsupervised learning finds patterns in inputs."])

    # Medium mode
    resp_med = client.post(
        "/api/v1/summaries/generate",
        data={"raw_text": sample_text, "length": "medium"},
    )
    assert resp_med.status_code == 200
    assert resp_med.json()["length_mode"] == "medium"

    # Lengthy mode
    resp_long = client.post(
        "/api/v1/summaries/generate",
        data={"raw_text": sample_text, "length": "lengthy"},
    )
    assert resp_long.status_code == 200
    assert resp_long.json()["length_mode"] == "lengthy"


def test_generate_summary_from_uploaded_txt_file(monkeypatch):
    file_content = (
        "Operating systems manage computer hardware and software resources, and provide common services for computer programs. "
        "Time-sharing operating systems schedule tasks for efficient use of the system and may also include accounting software "
        "for cost allocation of processor time, mass storage, printing, and other resources. The kernel is the core of an "
        "operating system, controlling all program execution and hardware access interfaces."
    ).encode("utf-8")
    _fixture_generation(monkeypatch, title="Operating systems", overview="Operating systems manage hardware and software resources.",
                        points=["The kernel controls program execution and hardware access."])

    resp = client.post(
        "/api/v1/summaries/generate",
        files={"file": ("operating_systems.txt", file_content, "text/plain")},
        data={"length": "medium"},
    )
    assert resp.status_code == 200
    data = resp.json()
    assert "operating" in data["title"].lower()
    assert data["source_type"] == "document"


def test_extract_from_17_slide_pptx_deck():
    """Verify that a 17-slide presentation extracts all 17 slides in full without early cutoff."""
    prs = Presentation()
    slide_layout = prs.slide_layouts[1]
    topics = [
        "Introduction to Database Systems",
        "Relational Data Model Concepts",
        "Entity Relationship Modeling",
        "SQL Queries and Joins",
        "Normalization First Normal Form",
        "Second Normal Form Dependencies",
        "Third Normal Form and BCNF",
        "Transaction Processing Concepts",
        "ACID Properties Explained",
        "Concurrency Control Mechanisms",
        "Two-Phase Locking Protocol",
        "Deadlock Prevention and Detection",
        "Database Recovery Techniques",
        "WAL Write Ahead Logging",
        "B-Tree and Hash Indexing",
        "Query Optimization Strategies",
        "Distributed Databases and Final Review",
    ]
    for idx, topic in enumerate(topics, start=1):
        slide = prs.slides.add_slide(slide_layout)
        slide.shapes.title.text = f"{idx}. {topic}"
        tf = slide.shapes.placeholders[1].text_frame
        tf.text = f"Key concept for lecture module {idx}: {topic}."
        p = tf.add_paragraph()
        p.text = f"Students must study the practical examples on slide {idx} for their exams."

    buf = io.BytesIO()
    prs.save(buf)
    pptx_bytes = buf.getvalue()

    text, title = extractor_service.extract_from_pptx(pptx_bytes, "database_lecture_full.pptx")
    # All 17 slides must appear in the extracted text
    for idx, topic in enumerate(topics, start=1):
        assert f"Slide {idx}:" in text
        assert topic in text

    # Verify Slide 17 is present (no early truncation at slide 9 or 10)
    assert "Slide 17: 17. Distributed Databases and Final Review" in text
    assert "Slide 1: 1. Introduction to Database Systems" in text


def test_generate_summary_gemini_failure_raises_502_or_503():
    """Insufficient source evidence cannot be presented as a summary after an outage."""
    from fastapi import HTTPException
    from httpx import ReadTimeout
    from unittest.mock import MagicMock
    mock_client = MagicMock()
    mock_client.models.generate_content.side_effect = ReadTimeout("Simulated Gemini API timeout")

    svc = summarizer_service.__class__(client=mock_client)
    with pytest.raises(HTTPException) as exc_info:
        svc.generate_summary(
            text="Operating systems manage hardware resources and allocate processor time to running tasks.",
            title_hint="OS Lecture",
        )
    assert exc_info.value.status_code == 503
    assert "temporarily unreachable" in exc_info.value.detail


def test_provider_outage_leaves_history_unchanged(monkeypatch):
    from unittest.mock import MagicMock
    from google.genai.errors import ServerError

    provider = MagicMock()
    provider.models.generate_content.side_effect = ServerError(503, {"error": {"message": "unavailable"}})
    monkeypatch.setattr(summarizer_service, "_client", provider)
    monkeypatch.setattr(summarizer_service, "_model_cooldowns", {})
    original_history = client.get("/api/v1/summaries").json()
    response = client.post("/api/v1/summaries/generate", data={
        "raw_text": (
            "Voltage describes the difference in electric potential between two points. "
            "Resistance limits charge flow in a circuit, while a voltmeter measures "
            "the potential difference between its two probes. Circuit measurements "
            "should include units so readers can interpret the values."
        ),
        "length": "medium", "focus_areas": '["key_definitions"]',
    })
    assert response.status_code == 503, response.text
    assert client.get("/api/v1/summaries").json() == original_history


def test_get_summaries_list_and_details_toggle_save_and_delete():
    # 1. Fetch summaries list
    list_resp = client.get("/api/v1/summaries")
    assert list_resp.status_code == 200
    items = list_resp.json()
    assert isinstance(items, list)
    assert len(items) > 0

    first_id = items[0]["id"]
    initial_saved = bool(items[0]["is_saved"])

    # 2. Fetch single summary
    detail_resp = client.get(f"/api/v1/summaries/{first_id}")
    assert detail_resp.status_code == 200
    assert detail_resp.json()["id"] == first_id

    # 3. Toggle save on -> verify persisted on re-fetch -> toggle save off
    save_resp = client.post(f"/api/v1/summaries/{first_id}/toggle-save")
    assert save_resp.status_code == 200
    assert save_resp.json()["id"] == first_id
    assert save_resp.json()["is_saved"] is (not initial_saved)

    refetch_resp = client.get(f"/api/v1/summaries/{first_id}")
    assert refetch_resp.status_code == 200
    assert refetch_resp.json()["is_saved"] is (not initial_saved)

    unsave_resp = client.post(f"/api/v1/summaries/{first_id}/toggle-save")
    assert unsave_resp.status_code == 200
    assert unsave_resp.json()["is_saved"] is initial_saved

    # 4. Delete summary
    del_resp = client.delete(f"/api/v1/summaries/{first_id}")
    assert del_resp.status_code == 200
    assert del_resp.json()["id"] == first_id

    # 5. Fetch deleted returns 404
    not_found_resp = client.get(f"/api/v1/summaries/{first_id}")
    assert not_found_resp.status_code == 404


def test_focus_areas_normalization_and_deterministic_post_filter():
    from app.schemas.summary import DefinitionItem, FormulaItem, SummarySchema

    # Mock full Gemini output where model produced everything
    full_output = SummarySchema(
        title="Cellular Biology Overview",
        overview="Cellular biology examines the fundamental units of biological life.",
        key_points=["Cells are the basic unit of life.", "Energy is converted in mitochondria."],
        definitions=[DefinitionItem(term="Mitochondria", definition="The powerhouse of the eukaryotic cell.")],
        formulas=[FormulaItem(formula="ATP -> ADP + Pi", explanation="Energy release reaction")],
        exam_points=["High probability question on ATP synthesis pathways"],
        simple_explanation="Think of the cell like a tiny bustling factory.",
        step_by_step=["Glycolysis takes place", "Krebs cycle occurs", "Electron transport chain generates ATP"],
        focus_areas=[],
    )

    # Case A: User selected ONLY key_definitions
    filtered_a = summarizer_service.enforce_focus_post_filter(full_output.model_copy(deep=True), ["key_definitions"])
    assert len(filtered_a.definitions) == 1
    assert filtered_a.definitions[0].term == "Mitochondria"
    assert filtered_a.formulas == []
    assert filtered_a.exam_points == []
    assert filtered_a.simple_explanation is None
    assert filtered_a.step_by_step == []
    assert filtered_a.focus_areas == ["key_definitions"]

    # Case B: User selected key_definitions AND step_by_step
    filtered_b = summarizer_service.enforce_focus_post_filter(full_output.model_copy(deep=True), ["key_definitions", "step_by_step"])
    assert len(filtered_b.definitions) == 1
    assert len(filtered_b.step_by_step) == 3
    assert filtered_b.formulas == []
    assert filtered_b.exam_points == []
    assert filtered_b.simple_explanation is None
    assert set(filtered_b.focus_areas) == {"key_definitions", "step_by_step"}

    # Case C: User selected NONE of the focus areas
    filtered_c = summarizer_service.enforce_focus_post_filter(full_output.model_copy(deep=True), [])
    assert filtered_c.definitions == []
    assert filtered_c.formulas == []
    assert filtered_c.exam_points == []
    assert filtered_c.simple_explanation is None
    assert filtered_c.step_by_step == []
    assert filtered_c.focus_areas == []


def test_difficulty_normalization():
    assert summarizer_service.normalize_difficulty("beginner") == "beginner"
    assert summarizer_service.normalize_difficulty("Easy") == "beginner"
    assert summarizer_service.normalize_difficulty("intermediate") == "intermediate"
    assert summarizer_service.normalize_difficulty(None) == "intermediate"
    assert summarizer_service.normalize_difficulty("advanced") == "advanced"
    assert summarizer_service.normalize_difficulty("Hard") == "advanced"


def test_generate_summary_endpoint_with_focus_areas_and_difficulty():
    from unittest.mock import MagicMock
    from app.schemas.summary import DefinitionItem, FormulaItem, SummarySchema

    mock_client = MagicMock()
    # Mock Gemini returning schema with multiple populated fields
    mock_resp = MagicMock()
    mock_resp.parsed = SummarySchema(
        title="Quantum Mechanics Fundamentals",
        overview="Quantum mechanics describes the physical properties of nature at the scale of atoms.",
        key_points=["Wave-particle duality governs subatomic particles.", "Heisenberg uncertainty principle limits precision."],
        definitions=[DefinitionItem(term="Wavefunction", definition="Mathematical description of quantum state.")],
        formulas=[FormulaItem(formula="E = h*f", explanation="Planck relation for photon energy")],
        exam_points=["Expect question on photoelectric effect"],
        simple_explanation="Think of particles as tiny ripples in a pond.",
        step_by_step=["Photon strikes electron", "Energy transferred instantaneously", "Electron emitted"],
        focus_areas=[],
    )
    mock_resp.text = mock_resp.parsed.model_dump_json()
    mock_client.models.generate_content.return_value = mock_resp

    orig_client = summarizer_service._client
    summarizer_service._client = mock_client
    try:
        sample_text = (
            "Quantum mechanics is a fundamental theory in physics that provides a description of the "
            "physical properties of nature at the scale of atoms and subatomic particles. It is the "
            "foundation of all quantum physics including quantum chemistry, quantum field theory, "
            "quantum technology, and quantum information science. Classical physics cannot explain it."
        )
        resp = client.post(
            "/api/v1/summaries/generate",
            data={
                "raw_text": sample_text,
                "length": "short",
                "difficulty": "beginner",
                "focus_areas": '["key_definitions"]',
            },
        )
        assert resp.status_code == 200
        data = resp.json()
        assert data["difficulty"] == "beginner"
        assert data["focus_areas"] == ["key_definitions"]
        assert len(data["definitions"]) == 1
        assert data["definitions"][0]["term"] == "Wavefunction"
        # Deterministically filtered: formulas, exam_points, simple_explanation, step_by_step MUST be empty/null
        assert data["formulas"] == []
        assert data["exam_points"] == []
        assert data["simple_explanation"] is None
        assert data["step_by_step"] == []
    finally:
        summarizer_service._client = orig_client


def test_adaptive_length_guidelines():
    for source_words in (30, 400, 750, 6000):
        specs = [
            summarizer_service.get_adaptive_length_spec(source_words, mode)
            for mode in ("short", "medium", "lengthy")
        ]
        for field in ("min_core_words", "max_core_words"):
            assert specs[0][field] < specs[1][field] < specs[2][field]
        assert specs[0]["max_core_words"] < source_words
        assert specs[1]["max_core_words"] < source_words


def test_token_budget_calculation():
    budget_short = summarizer_service.get_token_budget("short", 0)
    budget_med = summarizer_service.get_token_budget("medium", 0)
    budget_len = summarizer_service.get_token_budget("lengthy", 0)

    assert budget_short < budget_med < budget_len
    # Token budget increases when focus areas are selected
    budget_len_with_focus = summarizer_service.get_token_budget("lengthy", 5)
    assert budget_len_with_focus > budget_len


def test_output_validation():
    from app.schemas.summary import SummarySchema

    # Valid short summary on 700-word document (~100-160 words core)
    valid_short = SummarySchema(
        title="Valid Short",
        overview=(
            "This lecture provides an essential conceptual synthesis of cellular energy transduction, focusing on "
            "glycolysis and oxidative phosphorylation. Biological organisms depend on ATP as a universal energy currency, "
            "driving enzymatic processes and cellular survival across aerobic and anaerobic conditions."
        ),
        key_points=[
            "Glycolysis serves as the initial anaerobic pathway converting glucose into pyruvate and net ATP.",
            "Mitochondria facilitate high-yield oxidative phosphorylation via the electron transport chain.",
            "Membrane potential gradients drive ATP synthase mechanics to produce cellular energy.",
            "Feedback inhibition by high ATP concentrations regulates metabolic flux through phosphofructokinase.",
        ],
        definitions=[],
        formulas=[],
        exam_points=[],
        simple_explanation=None,
        step_by_step=[],
        focus_areas=[],
    )
    is_valid, msg = summarizer_service.validate_summary_output(valid_short, "short", 700)
    assert is_valid is True
    assert msg == ""

    # Invalid lengthy summary (only 1 key point, 20 words)
    invalid_lengthy = SummarySchema(
        title="Invalid Lengthy",
        overview="Too short overview.",
        key_points=["Only one point."],
        definitions=[],
        formulas=[],
        exam_points=[],
        simple_explanation=None,
        step_by_step=[],
        focus_areas=[],
    )
    is_valid_len, msg_len = summarizer_service.validate_summary_output(invalid_lengthy, "lengthy", 700)
    assert is_valid_len is False
    assert "outside the supported range" in msg_len


def test_all_five_focus_areas_simultaneously():
    from app.schemas.summary import DefinitionItem, FormulaItem, SummarySchema

    full_output = SummarySchema(
        title="Comprehensive Biochemistry",
        overview="Biochemistry bridges biology and chemistry.",
        key_points=["Key point 1", "Key point 2"],
        definitions=[
            DefinitionItem(term="Enzyme", definition="Biological catalyst."),
            DefinitionItem(term="enzyme", definition="Duplicate term that should be deduplicated."),
        ],
        formulas=[
            FormulaItem(formula="v = (Vmax * [S]) / (Km + [S])", explanation="Michaelis-Menten equation"),
            FormulaItem(formula="v = (Vmax * [S]) / (Km + [S])", explanation="Duplicate formula"),
        ],
        exam_points=["High yield comparison between competitive and noncompetitive inhibition"],
        simple_explanation="Think of an enzyme like a key opening a specific lock.",
        step_by_step=["Step 1: Substrate binds active site", "Step 2: Transition state formed", "Step 3: Products released"],
        focus_areas=[],
    )

    all_keys = ["key_definitions", "formulas_math", "exam_high_yield", "simple_explanation", "step_by_step"]
    filtered = summarizer_service.enforce_focus_post_filter(full_output, all_keys)

    # All 5 populated
    assert len(filtered.definitions) == 1  # Deduplicated case-insensitively
    assert filtered.definitions[0].term == "Enzyme"
    assert len(filtered.formulas) == 1  # Deduplicated
    assert len(filtered.exam_points) == 1
    assert filtered.simple_explanation == "Think of an enzyme like a key opening a specific lock."
    assert len(filtered.step_by_step) == 3
    assert set(filtered.focus_areas) == set(all_keys)


