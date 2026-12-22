from io import BytesIO
from types import SimpleNamespace
from uuid import uuid4

from fastapi.testclient import TestClient
from pptx import Presentation
from pypdf import PdfWriter

from app.api.v1.endpoints import documents
from app.api.v1.endpoints import study_plans
from app.core.security import get_current_user
from app.main import app


def test_pptx_upload_returns_saved_text_from_one_storage_request(monkeypatch):
    user_id = str(uuid4())
    payloads = []
    timestamp = "2026-01-02T09:00:00+00:00"

    class Documents:
        def insert(self, payload):
            assert payload["user_id"] == user_id
            payloads.append(payload)
            return self

        def select(self, fields):
            assert len(payloads) == 1 and "extracted_text" in fields
            return self

        def execute(self):
            return SimpleNamespace(data=[{**payloads[0], "created_at": timestamp}])

    def table(name):
        assert name == "documents"
        return Documents()

    presentation = Presentation()
    slide = presentation.slides.add_slide(presentation.slide_layouts[1])
    slide.shapes.title.text = "The water cycle"
    slide.placeholders[1].text = (
        "Evaporation changes liquid water into water vapor. As moist air cools, "
        "water vapor condenses into tiny droplets. Water falls as precipitation, "
        "then flows across land or soaks into the ground."
    )
    content = BytesIO()
    presentation.save(content)
    monkeypatch.setattr(documents, "database", lambda: SimpleNamespace(table=table))
    monkeypatch.setitem(app.dependency_overrides, get_current_user, lambda: {"id": user_id})

    response = TestClient(app).post(
        "/api/v1/documents",
        files={"file": ("lecture.pptx", content.getvalue(),
                        "application/vnd.openxmlformats-officedocument.presentationml.presentation")},
    )
    assert response.status_code == 201
    assert response.json()["created_at"] == timestamp
    assert "water vapor condenses" in response.json()["extracted_text"]
    assert len(payloads) == 1


def test_opening_one_document_queries_only_its_linked_material(monkeypatch):
    user_id, document_id = str(uuid4()), str(uuid4())
    tables = {}

    class Query:
        def __init__(self):
            self.filters = {}

        def select(self, fields):
            return self

        def eq(self, field, value):
            self.filters[field] = value
            return self

        def order(self, *_args, **_kwargs):
            return self

        def neq(self, field, value):
            self.filters[field] = value
            return self

        def execute(self):
            return SimpleNamespace(data=[])

    def table(name):
        tables[name] = Query()
        return tables[name]

    monkeypatch.setattr(documents, "database", lambda: SimpleNamespace(table=table))
    monkeypatch.setattr(documents, "document", lambda *_args, **_kwargs: {"id": document_id})
    monkeypatch.setitem(app.dependency_overrides, get_current_user, lambda: {"id": user_id})
    assert TestClient(app).get(f"/api/v1/documents/{document_id}").status_code == 200
    assert {name: query.filters for name, query in tables.items()} == {
        "summaries": {"user_id": user_id, "document_id": document_id},
        "learning_practice": {"user_id": user_id, "document_id": document_id},
        "study_plans": {"user_id": user_id, "source_id": document_id, "status": "deleted"},
    }


def test_study_upload_explains_unreadable_and_password_protected_files(monkeypatch):
    monkeypatch.setitem(app.dependency_overrides, study_plans.owner, lambda: str(uuid4()))
    protected = BytesIO()
    pdf = PdfWriter()
    pdf.add_blank_page(width=100, height=100)
    pdf.encrypt("sample-password")
    pdf.write(protected)
    client = TestClient(app)
    for filename, contents, expected in [
        ("locked.pdf", protected.getvalue(), "This PDF is password-protected. Upload an unlocked copy."),
        ("corrupt.pdf", b"invalid PDF", "Could not read this PDF. Open it and save a new copy before retrying."),
        ("corrupt.pptx", b"invalid PPTX", "Could not read this PowerPoint file. Upload an unlocked, readable .pptx copy."),
    ]:
        response = client.post("/api/v1/study-plans/sources", files={"file": (filename, contents)})
        assert response.status_code == 400
        assert response.json()["detail"] == expected
