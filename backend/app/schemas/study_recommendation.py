from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.study_plan import Mode

Complexity = Literal["Simple", "Moderate", "Complex"]


class RecommendationPreferences(BaseModel):
    model_config = ConfigDict(extra="forbid")
    weekdays: list[int] | None = None
    window_start: int | None = Field(default=None, ge=0, le=1439)
    window_end: int | None = Field(default=None, ge=0, le=1439)
    interval: int | None = Field(default=None, ge=1, le=720)
    frequency: int | None = Field(default=None, ge=1, le=60)
    items_per_session: int | None = Field(default=None, ge=1, le=100)
    summary_length: Literal["Short", "Medium", "Detailed"] = "Short"
    topics: list[str] | None = None


class StudyRecommendationRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    content_type: Mode
    timezone: str = Field(min_length=1, max_length=80)
    preferences: RecommendationPreferences | None = None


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
    unique_word_count: int | None = None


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
    summary_length: Literal["Short", "Medium", "Detailed"] = "Short"


class StudyRecommendationResponse(BaseModel):
    source_id: UUID
    content_type: Mode
    timezone: str
    analysis: StudySourceAnalysis
    recommendation: RecommendedStudySchedule | None = None
    explanation: str
    assumptions: list[str] = Field(default_factory=list)
