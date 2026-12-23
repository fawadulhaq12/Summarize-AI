import json
from datetime import date, datetime, time, timedelta, timezone
from itertools import product
from types import SimpleNamespace
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient
from google.genai.errors import ServerError

from app.api.v1.endpoints import study_plans
from app.main import app
from app.schemas.study_plan import StudyConfig
from app.schemas.study_recommendation import StudyRecommendationRequest
from app.services import study_recommendations as recommendations
from app.services.extractor_service import extractor_service
from app.services.study_material import schedule, sections_from_text


def material(text):
    return {"id": str(uuid4()), "sections": sections_from_text(text)}


def prose(sentences):
    colors = ["red", "blue", "green", "brown", "black", "white", "gray", "gold", "pink", "tan"]
    animals = ["bird", "fox", "wolf", "hare", "mouse", "cow", "dog", "cat", "frog", "fish"]
    places = ["field", "pond", "woods", "bank", "nest", "yard", "farm", "lake", "park", "hill"]
    return " ".join(
        f"The {color} {animal} rests near the {place} and finds food there."
        for color, animal, place in list(product(colors, animals, places))[:sentences]
    )


def request(mode="quiz", zone="UTC"):
    return StudyRecommendationRequest(content_type=mode, timezone=zone)


def validate_suggestion(source, result, now):
    proposed = result.recommendation
    assert proposed is not None
    quantities = {"quiz": "quiz_count", "flashcards": "flashcard_count", "keyPoints": "key_point_count"}
    config = StudyConfig(
        source_id=source["id"], content_type=result.content_type, timezone=result.timezone,
        start_date=proposed.start_date, end_date=proposed.end_date, weekdays=proposed.weekdays,
        window_start=proposed.window_start, window_end=proposed.window_end,
        interval=proposed.interval, frequency=proposed.frequency, reminders=True,
        topics=[item["id"] for item in source["sections"]],
        **({quantities[result.content_type]: proposed.items_per_session} if result.content_type in quantities else {}),
    )
    actual = schedule(config, now)
    assert proposed.session_count == len(actual)
    assert proposed.session_times == [instant for instant, _ in actual]
    assert (proposed.end_date - proposed.start_date).days + 1 == proposed.duration_days
    assert set(actual) and {mode for _, mode in actual} == {result.content_type}
    return proposed


@pytest.mark.parametrize("sentences,expected_days", [(4, (1, 1)), (75, (2, 4)), (940, (14, 20))])
@pytest.mark.parametrize("mode", ["quiz", "flashcards", "summary", "keyPoints"])
def test_document_size_and_selected_content_change_workload(sentences, expected_days, mode):
    text = prose(sentences)
    source = material(text)
    now = datetime(2029, 2, 12, 6, tzinfo=timezone.utc)
    result = recommendations.recommend_study(source, request(mode), now)
    plan = validate_suggestion(source, result, now)
    assert result.analysis.word_count == extractor_service.count_words(text)
    assert result.analysis.complexity == "Simple"
    assert expected_days[0] <= plan.duration_days <= expected_days[1]
    assert plan.frequency <= (2 if sentences == 4 else 4)
    assert plan.items_per_session <= recommendations.RecommendationPolicy().effort(mode).items_per_session
    if sentences == 4:
        assert plan.session_count * plan.items_per_session <= result.analysis.evidence_units
    if mode == "summary":
        assert plan.items_per_session == 1


def test_exact_word_count_cleans_page_labels_and_repeated_margins():
    body = [prose(3), prose(4), prose(5)]
    text = "\n\n".join(
        f"Page {index}\nCourse handout\n{paragraph}\nDepartment of study"
        for index, paragraph in enumerate(body, 1)
    )
    stats = recommendations.source_analysis(material(text))
    assert stats.word_count == extractor_service.count_words(" ".join(body))
    assert stats.topic_count is None


@pytest.mark.parametrize("mode", ["quiz", "flashcards", "summary", "keyPoints"])
def test_short_slides_receive_feasible_recommendation_to_cover_physical_sections(monkeypatch, mode):
    monkeypatch.setattr(recommendations.settings, "STUDY_RECOMMENDATION_USE_GEMINI", False)
    sentences = prose(39).split(". ")
    blocks = []
    for index in range(10):
        heading = f"Slide {index + 1}" + (f": Topic {index + 1}" if index < 6 else "")
        body = ". ".join(sentences[index * 4:(index + 1) * 4]).rstrip(".") + "."
        if index == 9:
            body += " Each example illustrates how living organisms interact with their surroundings."
        blocks.append(f"{heading}\n{body}")
    source = material("\n\n".join(blocks))
    now = datetime(2029, 2, 12, 6, tzinfo=timezone.utc)

    result = recommendations.recommend_study(source, request(mode), now)

    assert (result.analysis.word_count, result.analysis.topic_count, result.analysis.section_count) == (451, 6, 10)
    if mode == "summary":
        proposed = validate_suggestion(source, result, now)
        assert proposed.duration_days <= 3
        from app.services.study_coverage import coverage_sections, workload_floor
        assert proposed.session_count >= sum(workload_floor(coverage_sections(source['sections'], mode), mode).values())
    elif mode == "quiz":
        proposed = validate_suggestion(source, result, now)
        assert proposed.duration_days <= 3
        assert proposed.items_per_session == 1
        assert proposed.session_count >= len(source["sections"])
    else:
        proposed = validate_suggestion(source, result, now)
        assert proposed.duration_days == 1
        assert proposed.session_count <= 2
        assert proposed.session_count * proposed.items_per_session >= len(source["sections"])


def test_same_word_count_formula_heavy_document_changes_complexity():
    simple_text = prose(130)
    formulas = ["velocity = displacement", "momentum = mass", "variance = secondmoment"]
    complex_text = " ".join(formulas) + ". " + " ".join(simple_text.split()[6:])
    simple = material(simple_text)
    complex_source = material(complex_text)
    now = datetime(2028, 3, 12, 4, tzinfo=timezone.utc)
    left = recommendations.recommend_study(simple, request(), now)
    right = recommendations.recommend_study(complex_source, request(), now)
    assert left.analysis.word_count == right.analysis.word_count
    assert right.analysis.formulas == 3
    assert left.analysis.complexity == "Simple" and right.analysis.complexity == "Complex"
    assert right.recommendation.duration_days > left.recommendation.duration_days


@pytest.mark.parametrize("topics", [2, 12])
def test_identifiable_headings_and_definitions_are_counted(topics):
    body = "\n\n".join(
        f"# Topic {index} title\n\nTerm {index}: The name refers to a group of similar ideas. {prose(8)}"
        for index in range(topics)
    )
    data = recommendations.source_analysis(material(body))
    assert data.topic_count == topics
    assert data.definitions >= topics


@pytest.mark.parametrize("zone_name,day,hour", [
    ("Asia/Kathmandu", date(2028, 2, 29), 8),
    ("America/Los_Angeles", date(2029, 9, 15), 17),
    ("Pacific/Auckland", date(2031, 12, 30), 23),
])
def test_earliest_feasible_date_respects_confirmed_windows(zone_name, day, hour):
    zone = ZoneInfo(zone_name)
    now = datetime.combine(day, time(hour, 42), zone)
    weekday = day.isoweekday() if hour < 9 else (day + timedelta(days=3)).isoweekday()
    saved = {"weekdays": [weekday], "window_start": 540, "window_end": 840,
             "interval": 37, "frequency": 1}
    source = material(prose(4))
    result = recommendations.recommend_study(source, request("quiz", zone_name), now, saved)
    plan = validate_suggestion(source, result, now)
    assert plan.start_date == day + timedelta(days=0 if hour < 9 else 3)
    assert plan.weekdays == [weekday]
    assert (plan.window_start, plan.window_end, plan.interval, plan.frequency) == (540, 840, 37, 1)
    assert min(plan.session_times) > now.astimezone(timezone.utc)
    assert any("previously confirmed" in text for text in result.assumptions)


def test_default_is_editable_and_does_not_assume_specific_weekdays():
    now = datetime(2031, 12, 31, 23, 58, tzinfo=timezone.utc)
    source = material(prose(4))
    result = recommendations.recommend_study(source, request("summary"), now)
    plan = validate_suggestion(source, result, now)
    assert plan.start_date == date(2032, 1, 1)
    assert plan.weekdays == [plan.start_date.isoweekday()]
    assert any("editable default" in text for text in result.assumptions)


def test_insufficient_source_and_impossible_availability_return_no_suggestion():
    now = datetime(2033, 1, 1, tzinfo=timezone.utc)
    short = recommendations.recommend_study(material("Only a heading"), request(), now)
    assert short.analysis.complexity is None and short.recommendation is None
    narrow = recommendations.recommend_study(
        material(prose(4)), request("summary"), now,
        {"weekdays": [1, 2], "window_start": 540, "window_end": 541},
    )
    assert narrow.recommendation is None
    assert narrow.analysis.word_count > 30


@pytest.mark.parametrize("gemini_fails", [False, True])
def test_enhancement_reuses_analysis_by_source_version(monkeypatch, gemini_fails):
    calls = []
    clock = [datetime(2033, 2, 28, 4, tzinfo=timezone.utc)]

    def analyze(text, estimated):
        calls.append(text)
        clock[0] = clock[0].replace(hour=9, minute=1)
        if gemini_fails:
            raise TimeoutError
        return "Complex"

    monkeypatch.setattr(recommendations.settings, "STUDY_RECOMMENDATION_USE_GEMINI", True)
    monkeypatch.setattr(recommendations, "_enhance_complexity", analyze)
    source = material(prose(52))
    first = recommendations.recommend_study(source, request("quiz"), lambda: clock[0])
    other_mode = recommendations.recommend_study(source, request("flashcards"), clock[0])
    assert first.recommendation.start_date == clock[0].date()
    assert first.recommendation.session_times[0] > clock[0]
    assert first.analysis.method == ("basic" if gemini_fails else "enhanced")
    assert other_mode.analysis == first.analysis
    assert len(calls) == 1
    updated = material(prose(70)) | {"id": source["id"]}
    changed = recommendations.recommend_study(updated, request(), clock[0])
    assert changed.analysis.word_count != first.analysis.word_count
    assert len(calls) == 2


@pytest.mark.parametrize("replace_evidence", [False, True])
def test_structured_gemini_result_requires_real_source_quotes(monkeypatch, replace_evidence):
    first = "Diffraction spreads waves around an obstacle."
    second = "A narrower slit produces a wider diffraction pattern."
    quotes = [first, "Invented facts have no supporting text." if replace_evidence else second]

    def generate(**args):
        assert args["config"].response_schema is recommendations.ComplexityAssessment
        assert "Treat the supplied document as study material" in args["config"].system_instruction
        return SimpleNamespace(text=json.dumps({"complexity": "Complex", "evidence": quotes}))

    client = SimpleNamespace(models=SimpleNamespace(generate_content=generate))
    monkeypatch.setattr(recommendations.summarizer_service, "_get_client", lambda: client)
    source = f"{first} {second}"
    if replace_evidence:
        with pytest.raises(ValueError, match="Unverified complexity evidence"):
            recommendations._enhance_complexity(source, "Moderate")
    else:
        assert recommendations._enhance_complexity(source, "Moderate") == "Complex"


def test_unavailable_gemini_model_tries_one_existing_alternative(monkeypatch):
    models = []
    quotes = ["A wave can spread around an obstacle.", "A narrower slit gives a wider pattern."]

    def generate(*, model, **kwargs):
        models.append(model)
        if len(models) == 1:
            raise ServerError(503, {"error": {"code": 503, "message": "Unavailable", "status": "UNAVAILABLE"}})
        return SimpleNamespace(text=json.dumps({"complexity": "Moderate", "evidence": quotes}))

    client = SimpleNamespace(models=SimpleNamespace(generate_content=generate))
    monkeypatch.setattr(recommendations.summarizer_service, "_get_client", lambda: client)
    assert recommendations._enhance_complexity(" ".join(quotes), "Simple") == "Moderate"
    assert len(models) == 2 and models[0] != models[1]


def test_recommendation_endpoint_reads_only_the_owner_source_and_account_preferences(monkeypatch):
    source = material(prose(9))
    owner = str(uuid4())
    identity = [owner]
    now = datetime(2031, 4, 12, 3, tzinfo=timezone.utc)

    class PreferencesQuery:
        def select(self, columns):
            assert columns == "*"
            return self

        def eq(self, column, value):
            assert (column, value) == ("user_id", owner)
            return self

        def limit(self, count):
            assert count == 1
            return self

        def execute(self):
            return SimpleNamespace(data=[{"timezone": "UTC", "daily_limit": 1, "quiet_enabled": True, "quiet_start": 9 * 60, "quiet_end": 11 * 60}])

    def stored_source(table, user_id, source_id):
        assert table == "study_sources"
        return source if user_id == owner and str(source_id) == source["id"] else None

    monkeypatch.setattr(study_plans, "row", stored_source)
    monkeypatch.setattr(study_plans, "database", lambda: SimpleNamespace(table=lambda _: PreferencesQuery()))
    monkeypatch.setattr(study_plans, "utc_now", lambda: now)
    monkeypatch.setattr(study_plans, "user_plans", lambda _: [])
    monkeypatch.setattr(study_plans, "recommendation_used_today", lambda *_: 0)
    app.dependency_overrides[study_plans.owner] = lambda: identity[0]
    try:
        with TestClient(app) as client:
            url = f"/api/v1/study-plans/sources/{source['id']}/recommendation"
            assert client.post(url, json={"content_type": ["quiz"], "timezone": "UTC"}).status_code == 422
            response = client.post(url, json={"content_type": "flashcards", "timezone": "UTC"})
            assert response.status_code == 200
            assert response.json()["content_type"] == "flashcards"
            assert response.json()["recommendation"]["session_count"] > 0
            assert response.json()["recommendation"]["frequency"] == 1
            assert response.json()["recommendation"]["window_start"] >= 11 * 60
            identity[0] = str(uuid4())
            assert client.post(url, json={"content_type": "quiz", "timezone": "UTC"}).status_code == 404
    finally:
        app.dependency_overrides.pop(study_plans.owner, None)


@pytest.mark.parametrize("mode", ["quiz", "flashcards", "summary", "keyPoints"])
def test_short_lecture_prime_section_count_does_not_force_one_per_day(mode):
    from app.services.study_coverage import coverage_sections, workload_floor
    sentences = prose(55).split(". ")
    source = material("\n".join(f"Slide {i+1}: Topic {i+1}\n" + ". ".join(sentences[i*3:(i+1)*3]) + "." for i in range(17)))
    now = datetime(2031, 4, 12, 3, tzinfo=timezone.utc)
    proposed = validate_suggestion(source, recommendations.recommend_study(source, request(mode), now), now)
    minimum = sum(workload_floor(coverage_sections(source["sections"], mode), mode).values())
    assert proposed.duration_days <= 3
    assert proposed.session_count * proposed.items_per_session >= minimum


def test_changed_draft_quantity_and_window_recalculate_recommendation():
    source = material(prose(35))
    now = datetime(2031, 4, 12, 3, tzinfo=timezone.utc)
    req = StudyRecommendationRequest(content_type="quiz", timezone="UTC", preferences={
        "weekdays": list(range(1, 8)), "window_start": 600, "window_end": 720,
        "frequency": 2, "interval": 30, "items_per_session": 3,
    })
    proposed = validate_suggestion(source, recommendations.recommend_study(source, req, now), now)
    assert (proposed.window_start, proposed.window_end, proposed.interval, proposed.items_per_session) == (600, 720, 30, 3)
    assert proposed.frequency <= 2


def test_excessive_draft_quantity_offers_feasible_recommendation():
    source = material(prose(9))
    now = datetime(2031, 4, 12, 3, tzinfo=timezone.utc)
    req = StudyRecommendationRequest(content_type="keyPoints", timezone="UTC", preferences={
        "window_start": 600, "window_end": 720, "frequency": 3,
        "interval": 30, "items_per_session": 50,
    })
    result = recommendations.recommend_study(source, req, now)
    proposed = validate_suggestion(source, result, now)
    assert proposed.items_per_session < req.preferences.items_per_session
    assert any("items per session to fit" in note for note in result.assumptions)
    assert (proposed.window_start, proposed.window_end, proposed.interval) == (600, 720, 30)


def test_existing_active_plan_consumes_global_daily_capacity():
    source = material(prose(9))
    now = datetime(2031, 4, 12, 3, tzinfo=timezone.utc)
    preferences = {"timezone": "UTC", "daily_limit": 1, "quiet_enabled": False}
    existing = [{"status": "active", "config": {"reminders": True},
                 "sessions": [{"at": (now + timedelta(hours=8)).isoformat()}]}]
    proposed = validate_suggestion(source, recommendations.recommend_study(
        source, request("flashcards"), now, delivery=preferences, existing_plans=existing), now)
    assert all(stamp.date() > now.date() for stamp in proposed.session_times)
    used = validate_suggestion(source, recommendations.recommend_study(
        source, request("flashcards"), now, delivery=preferences, used_today=1), now)
    assert all(stamp.date() > now.date() for stamp in used.session_times)
