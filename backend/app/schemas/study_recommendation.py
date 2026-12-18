from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.study_plan import Mode

Complexity = Literal["Simple", "Moderate", "Complex"]


class StudyRecommendationRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    content_type: Mode
    timezone: str = Field(min_length=1, max_length=80)


class StudySourceAnalysis(BaseModel):
    word_count: int
    topic_count: int | None
    section_count: int
    complexity: Complexity | None
    method: Literal["basic", "enhanced"] = "basic"
    technical_terms: int
    definitions: int
    formulas: int
    evidence_units: int


class RecommendedStudySchedule(BaseModel):
    duration_days: int
    start_date: date
    end_date: date
    weekdays: list[int]
    window_start: int
    window_end: int
    interval: int
    frequency: int
    items_per_session: int
    session_times: list[datetime]
    session_count: int


class StudyRecommendationResponse(BaseModel):
    source_id: UUID
    content_type: Mode
    timezone: str
    analysis: StudySourceAnalysis
    recommendation: RecommendedStudySchedule | None = None
    explanation: str
    assumptions: list[str] = Field(default_factory=list)
