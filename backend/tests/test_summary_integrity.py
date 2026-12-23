from unittest.mock import MagicMock

import pytest
from fastapi import HTTPException
from google.genai.errors import ServerError
from httpcore import ReadTimeout as CoreReadTimeout
from httpx import ReadTimeout

from app.schemas.summary import SummarySchema
from app.services import summary_service
from app.services.summarizer_service import SUMMARY_CANDIDATE_MODELS, SummarizerService, priority_evidence
from app.core.config import settings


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


@pytest.mark.parametrize("failure", [
    ServerError(500, {"error": {"message": "internal failure"}}),
    ReadTimeout("read deadline"),
    CoreReadTimeout("read deadline"),
])
def test_summary_uses_stable_fallback_and_skips_recent_failed_model(monkeypatch, failure):
    monkeypatch.setattr(settings, "GEMINI_MODEL", "gemini-flash-latest")
    response = MagicMock(parsed=SummarySchema(
        title="Circuits", overview="Current measures the flow of electric charge.",
        key_points=["Resistance limits current in a circuit."],
    ))
    provider = MagicMock()
    provider.models.generate_content.side_effect = [failure, response, response]
    service = SummarizerService(client=provider)
    source = "Current measures the flow of charge. Resistance limits current in a circuit."
    assert service.generate_summary(source).title == "Circuits"
    assert service.generate_summary(source).title == "Circuits"
    calls = [entry.kwargs for entry in provider.models.generate_content.call_args_list]
    assert [entry["model"] for entry in calls] == [
        "gemini-flash-latest", "gemini-3.5-flash-lite", "gemini-3.5-flash-lite",
    ]
    assert all(entry["config"].http_options.timeout <= 10_000 for entry in calls)
    assert all(source in entry["contents"] for entry in calls)


def test_complete_medium_summary_needs_only_one_provider_call(monkeypatch):
    monkeypatch.setattr(settings, "GEMINI_MODEL", "gemini-flash-latest")
    source = " ".join(["When a sediment layer is buried, pressure compacts it and minerals may cement grains."] * 24)
    provider = MagicMock()
    provider.models.generate_content.return_value.parsed = SummarySchema(
        title="Sedimentary layers", overview="Compaction and cementation contribute to the formation of sedimentary rock. " * 8,
        key_points=["Buried sediment experiences pressure.", "Minerals can cement separate grains.", "Compaction changes the structure of sediment."],
    )
    result = SummarizerService(client=provider).generate_summary(source, length="medium")
    assert len(result.key_points) == 3
    provider.models.generate_content.assert_called_once()


def test_provider_outage_returns_retryable_error_and_respects_cooldown(monkeypatch):
    monkeypatch.setattr(settings, "GEMINI_MODEL", "gemini-flash-latest")
    provider = MagicMock()
    provider.models.generate_content.side_effect = ServerError(503, {"error": {"message": "unavailable"}})
    service = SummarizerService(client=provider)
    source = (
        "Slide 1: Resistance\nResistance is the opposition to the flow of electric charge.\n"
        "Ohm's law relates voltage, current and resistance in a circuit.\n"
        "Slide 2: Voltage\nVoltage is the difference in electric potential between two points.\n"
        "A voltmeter measures potential difference between two selected points.\n"
        "Slide 3: Measurement\nA series circuit contains one continuous path for current.\n"
        "Measurement readings must specify the units of the quantity being measured."
    )
    for _ in range(2):
        with pytest.raises(HTTPException) as error:
            service.generate_summary(source, "Circuits", length="medium", focus_areas=["key_definitions"])
        assert error.value.status_code == 503
    assert [call.kwargs["model"] for call in provider.models.generate_content.call_args_list] == [
        "gemini-flash-latest", *SUMMARY_CANDIDATE_MODELS,
    ]


@pytest.mark.parametrize("length, mode", [("short", "SHORT"), ("medium", "MEDIUM"), ("detailed", "LENGTHY")])
@pytest.mark.parametrize("difficulty", ["beginner", "intermediate"])
def test_requested_length_and_difficulty_reach_provider(length, mode, difficulty):
    source = "Electric current measures the rate of charge flow. Resistance opposes that flow."
    provider = MagicMock()
    provider.models.generate_content.return_value.parsed = SummarySchema(
        title="Circuits", overview="Current tells us how quickly electric charge moves.",
        key_points=["Resistance makes it harder for charge to move."],
    )
    SummarizerService(client=provider).generate_summary(source, length=length, difficulty=difficulty)
    prompt = provider.models.generate_content.call_args.kwargs["contents"]
    assert source in prompt
    assert f"SUMMARY LENGTH SPECIFICATION: {mode} MODE" in prompt
    assert f"DIFFICULTY LEVEL: {difficulty.upper()}" in prompt
