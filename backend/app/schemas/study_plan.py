from datetime import date
from typing import Annotated, Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, StrictInt, model_validator

Mode = Literal["quiz", "flashcards", "summary", "keyPoints"]
Text = Annotated[str, Field(min_length=1, max_length=1200)]


class StudyConfig(BaseModel):
    model_config = ConfigDict(extra="forbid")

    source_id: UUID
    content_type: Mode
    weekdays: list[int] = Field(min_length=1, max_length=7)
    start_date: date
    end_date: date
    timezone: str = Field(min_length=1, max_length=80)
    device_time: AwareDatetime | None = Field(default=None, exclude=True)
    window_start: int = Field(ge=0, le=1439)
    window_end: int = Field(ge=0, le=1439)
    interval: int = Field(strict=True, ge=1, le=720)
    interval_unit: Literal["minutes", "hours"] | None = None
    frequency: int = Field(strict=True, ge=1, le=60)
    confirmed_slots: list[StrictInt] | None = Field(default=None, exclude=True, min_length=1, max_length=240)
    reminders: bool
    topics: list[str] = Field(min_length=1, max_length=128)
    quiz_count: int = Field(default=1, ge=1, le=50)
    quiz_session_policy: Literal["single_mcq", "assigned_batch"] | None = None
    quiz_difficulty: Literal["Easy", "Medium", "Hard", "Mixed"] = "Medium"
    difficulty_locked: bool | None = None
    quiz_type: Literal["Single-Answer Multiple Choice", "Multiple-Answer Multiple Choice", "True / False"] = "Single-Answer Multiple Choice"
    flashcard_count: int = Field(default=10, ge=1, le=50)
    summary_length: Literal["Short", "Medium", "Detailed"] = "Short"
    key_point_count: int = Field(default=5, ge=1, le=20)

    @model_validator(mode="after")
    def validate_interval_unit(self):
        if self.interval_unit == "hours" and self.interval % 60:
            raise ValueError("An interval entered in hours must be a whole number of hours.")
        return self

    def quantity(self, mode: Mode) -> int:
        return {"quiz": self.quiz_count, "flashcards": self.flashcard_count,
                "summary": 1, "keyPoints": self.key_point_count}[mode]

    def with_assigned_quiz(self, *, new_plan=False):
        if self.content_type != "quiz":
            return self
        if new_plan:
            return self.model_copy(update={
                "quiz_count": 1,
                "quiz_type": "Single-Answer Multiple Choice",
                "quiz_session_policy": "single_mcq",
            })
        single = self.quiz_count == 1 and self.quiz_type == "Single-Answer Multiple Choice"
        return self.model_copy(update={
            "quiz_session_policy": "single_mcq" if single else "assigned_batch",
        })


class CreateStudyPlan(StudyConfig):
    id: UUID


class GroundedItem(BaseModel):
    topic: Text
    evidence: Text


class QuizItem(GroundedItem):
    question: Text
    options: list[Text]
    correct: list[int]
    explanation: Text
    difficulty: Literal["Easy", "Medium", "Hard"]


class FlashcardItem(GroundedItem):
    front: Text
    back: Text


class RevisionItem(GroundedItem):
    title: Text
    paragraphs: list[Text] = Field(min_length=1, max_length=8)


class KeyPointItem(GroundedItem):
    point: Text


class QuizBatch(BaseModel):
    items: list[QuizItem]


class FlashcardBatch(BaseModel):
    items: list[FlashcardItem]


class RevisionBatch(BaseModel):
    items: list[RevisionItem]


class KeyPointBatch(BaseModel):
    items: list[KeyPointItem]


class StudyProgress(BaseModel):
    answers: dict[str, list[int]] = Field(default_factory=dict, max_length=50)
    reviewed: list[str] = Field(default_factory=list, max_length=50)


class PlanStatus(BaseModel):
    status: Literal["active", "paused", "deleted"]
    confirm_remaining: bool = False


class StudyDeliveryPreferences(BaseModel):
    model_config = ConfigDict(extra="forbid")
    enabled: bool = True
    quiet_enabled: bool = False
    quiet_start: int = Field(default=1320, ge=0, le=1439)
    quiet_end: int = Field(default=420, ge=0, le=1439)
    daily_limit: int | None = Field(default=None, strict=True, ge=1, le=240)
    timezone: str = Field(default="UTC", min_length=1, max_length=80)
    smart_revision: bool = False
    adaptive_difficulty: bool = False

    @model_validator(mode="after")
    def valid_quiet_hours(self):
        if self.quiet_enabled and self.quiet_start == self.quiet_end:
            raise ValueError("Quiet Hours must have different start and end times.")
        return self
