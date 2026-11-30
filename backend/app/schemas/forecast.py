from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel

Band = Literal["low", "moderate", "high"]


class ForecastDay(BaseModel):
    date: date
    probability: float
    base_probability: float
    band: Band


class Explanation(BaseModel):
    trigger: str
    label: str
    direction: Literal["raises", "lowers"]
    strength: Literal["low", "medium", "high"]


class CustomTriggerStatus(BaseModel):
    id: str
    name: str
    status: Literal["learning", "active"]
    present: int
    absent: int
    events: int
    non_events: int


class NumericPersonalization(BaseModel):
    id: Literal["sleep_hours", "stress_level"]
    label: str
    status: Literal["learning", "active", "inactive"]
    known_days: int
    needed_days: int
    events: int
    non_events: int
    needed_events: int
    direction: Literal["raises", "lowers"] | None
    strength: Literal["low", "medium", "high"] | None


class BandThresholds(BaseModel):
    """Band boundaries used for `band` (low < low_threshold <= moderate < high <= high)."""
    low: float
    high: float
    status: Literal["fixed", "learning", "personal", "off"]
    usual_rate: float
    known_days: int
    events: int
    non_events: int
    needed_days: int
    needed_events: int


class ModelInfo(BaseModel):
    name: str
    sha: str
    clinical_validation: bool = False


class ForecastResponse(BaseModel):
    as_of_date: date
    mode: Literal["population", "history", "current"]
    last_observed_date: date | None
    days_since_last_record: int | None
    migraine_today: Literal[0, 1] | None
    standard_signal_reliability: float
    days: list[ForecastDay]
    peak_day: date
    explanations: list[Explanation]
    custom_triggers: list[CustomTriggerStatus]
    numeric_personalization: list[NumericPersonalization]
    band_thresholds: BandThresholds
    model: ModelInfo
    generated_at: datetime


class HistoryPoint(BaseModel):
    date: date
    probability: float
    band: Band
    low_threshold: float
    high_threshold: float


class ForecastHistory(BaseModel):
    points: list[HistoryPoint]


class WeatherEvidence(BaseModel):
    pressure_delta_hpa: float
    temp_delta_c: float
    pressure_today_hpa: float
    temp_today_c: float


class WeatherSuggestion(BaseModel):
    date: date
    suggested: Literal[0, 1] | None
    evidence: WeatherEvidence | None
    source: Literal["open-meteo"] | None
    reason: str


class Health(BaseModel):
    status: Literal["ok", "degraded"]
    model_loaded: bool
    model_sha: str | None
    model_version: str | None
