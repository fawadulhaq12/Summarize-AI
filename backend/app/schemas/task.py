from datetime import date
from typing import Annotated, Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, StrictBool, StringConstraints, model_validator

Title = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=250)]
Description = Annotated[str, StringConstraints(strip_whitespace=True, max_length=4000)]
Category = Annotated[str, StringConstraints(strip_whitespace=True, max_length=100)]


class TaskInput(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Title
    description: Description | None = None
    category: Category | None = None
    priority: Literal["none", "low", "medium", "high"] = "medium"
    due_date: date | None = None
    due_at: AwareDatetime | None = None
    reminder_at: AwareDatetime | None = None

    @model_validator(mode="after")
    def validate_deadline(self):
        if self.due_date is None and (self.due_at is not None or self.reminder_at is not None):
            raise ValueError("Choose a due date before setting a time or reminder.")
        if self.due_at and self.reminder_at and self.reminder_at > self.due_at:
            raise ValueError("Choose a reminder at or before the deadline.")
        return self


class TaskCreate(TaskInput):
    id: UUID


class TaskCompletion(BaseModel):
    model_config = ConfigDict(extra="forbid")

    is_completed: StrictBool


class TaskRecord(TaskInput):
    id: UUID
    created_at: AwareDatetime
    is_completed: bool = Field(default=False)
    completed_at: AwareDatetime | None = None
