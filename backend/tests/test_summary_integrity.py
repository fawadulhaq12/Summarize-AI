from unittest.mock import MagicMock

import pytest
from fastapi import HTTPException

from app.schemas.summary import SummarySchema
from app.services import summary_service
from app.services.summarizer_service import SummarizerService, priority_evidence


def test_summary_deletion_is_owner_scoped_in_local_and_remote_storage(monkeypatch):
    monkeypatch.setattr(summary_service, "is_supabase_configured", lambda: False)
    monkeypatch.setitem(summary_service._mock_summaries, "private-test", {"user_id": "owner"})
    assert not summary_service.SummaryStorageService.delete_summary("other", "private-test")
    assert "private-test" in summary_service._mock_summaries
    assert summary_service.SummaryStorageService.delete_summary("owner", "private-test")

    remote = MagicMock()
    query = remote.table.return_value.delete.return_value
    query.eq.return_value = query
    query.execute.return_value.data = []
    monkeypatch.setattr(summary_service, "is_supabase_configured", lambda: True)
    monkeypatch.setattr(summary_service, "get_supabase_admin_client", lambda: remote)
    assert not summary_service.SummaryStorageService.delete_summary("other", "private-test")
    assert [entry.args for entry in query.eq.call_args_list] == [("id", "private-test"), ("user_id", "other")]


def test_remote_summary_failure_is_not_reported_as_saved(monkeypatch):
    remote = MagicMock()
    remote.table.return_value.insert.return_value.execute.side_effect = RuntimeError("offline")
    monkeypatch.setattr(summary_service, "is_supabase_configured", lambda: True)
    monkeypatch.setattr(summary_service, "get_supabase_admin_client", lambda: remote)
    count = len(summary_service._mock_summaries)
    with pytest.raises(HTTPException) as error:
        summary_service.SummaryStorageService.save_document_and_summary(
            "owner", "Circuits", "document", "short", "intermediate", "Electric current is charge flow.",
            SummarySchema(title="Circuits", overview="Current describes charge flow.", key_points=["Current is charge flow."]),
        )
    assert error.value.status_code == 503
    assert len(summary_service._mock_summaries) == count


def test_summary_format_and_later_source_sections_are_supplied_to_ai():
    text = "Slide 1\nDefinition: Electric current is the rate of charge flow.\n\nSlide 2\nFormula: Voltage equals current times resistance, V = I × R."
    priorities = priority_evidence(text)
    assert any("V = I × R" in item for item in priorities)
    provider = MagicMock()
    provider.models.generate_content.return_value.parsed = SummarySchema(
        title="Circuits", overview="Current is charge flow.", key_points=["Voltage equals current times resistance."])
    service = SummarizerService(client=provider)
    service.generate_summary(text, summary_type="examNotes")
    exam_prompt = provider.models.generate_content.call_args.kwargs["contents"]
    service.generate_summary(text, summary_type="quickRevision")
    revision_prompt = provider.models.generate_content.call_args.kwargs["contents"]
    assert "examinable principles" in exam_prompt
    assert "compact retrieval cues" in revision_prompt
    assert text in exam_prompt and text in revision_prompt


def test_daily_quota_has_explicit_error():
    class QuotaError(Exception):
        code = 429
        details = {"error": {"details": [{"@type": "google.rpc.QuotaFailure", "violations": [{"quotaId": "GenerateRequestsPerDay"}]}]}}

    provider = MagicMock()
    provider.models.generate_content.side_effect = QuotaError("429")
    with pytest.raises(HTTPException) as error:
        SummarizerService(client=provider).generate_summary("Electric current is the rate at which charge moves through a conductor.")
    assert error.value.status_code == 429
    assert "daily quota" in error.value.detail.lower()
