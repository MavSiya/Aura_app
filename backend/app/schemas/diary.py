from datetime import date, datetime
from typing import Literal

from pydantic import AwareDatetime, BaseModel, Field

from app.schemas.common import TRIGGER_ID_PATTERN, Binary

Source = Literal["derived", "manual", "auto_confirmed", "auto_edited"]


class DiaryEntryIn(BaseModel):
    migraine: Binary = None
    triggers: dict[str, Binary] = Field(default_factory=dict)
    sources: dict[str, Source] = Field(default_factory=dict)
    raw: dict = Field(default_factory=dict)
    client_updated_at: AwareDatetime


class DiaryEntryOut(BaseModel):
    date: date
    migraine: Binary
    triggers: dict[str, Binary]
    sources: dict[str, str]
    raw: dict
    client_updated_at: datetime
    server_updated_at: datetime
    seq: int
    deleted: bool
    applied: bool = True  # PUT only: false when a newer version on the server won (last-write-wins)


class TriggerCreate(BaseModel):
    name: str = Field(min_length=1, max_length=200)
    category: str = Field(default="other", max_length=50)
    icon: str = Field(default="sun.max", max_length=100)
    id: str | None = Field(default=None, pattern=TRIGGER_ID_PATTERN)


class TriggerUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=200)
    category: str | None = Field(default=None, max_length=50)
    icon: str | None = Field(default=None, max_length=100)
    archived: bool | None = None


class TriggerOut(BaseModel):
    id: str
    name: str
    category: str
    icon: str
    archived: bool
    seq: int
    server_updated_at: datetime


class Medication(BaseModel):
    name: str = Field(max_length=200)
    dosage: str = Field(default="", max_length=100)
    taken_at: AwareDatetime
    is_preventative: bool = False


class EpisodeIn(BaseModel):
    started_at: AwareDatetime
    ended_at: AwareDatetime | None = None
    pain: int = Field(ge=0, le=10)
    symptoms: list[str] = Field(default_factory=list)
    location: str = Field(default="", max_length=100)
    relief: str = Field(default="ongoing", max_length=50)
    relief_at: AwareDatetime | None = None
    notes: str = Field(default="", max_length=5000)
    meds: list[Medication] = Field(default_factory=list)
    client_updated_at: AwareDatetime


class EpisodeOut(BaseModel):
    id: str
    started_at: datetime
    ended_at: datetime | None
    pain: int
    symptoms: list[str]
    location: str
    relief: str
    relief_at: datetime | None
    notes: str
    meds: list[dict]
    client_updated_at: datetime
    server_updated_at: datetime
    seq: int
    deleted: bool
    applied: bool = True  # PUT only: false when a newer version on the server won (last-write-wins)


class SyncPull(BaseModel):
    entries: list[DiaryEntryOut]
    triggers: list[TriggerOut]
    episodes: list[EpisodeOut]
    latest_seq: int
