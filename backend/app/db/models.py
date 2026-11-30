"""Database tables. Every user-owned row carries `seq`, the value of the owner's
change counter at the time of its last write — clients pull with `since_seq`."""
from datetime import date, datetime, timezone

from sqlalchemy import (
    JSON,
    Boolean,
    Date,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    String,
    Text,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.db.session import Base


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class User(Base):
    __tablename__ = "users"
    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    display_name: Mapped[str | None] = mapped_column(String(200))
    timezone: Mapped[str] = mapped_column(String(64), default="UTC")
    profile: Mapped[dict] = mapped_column(JSON, default=dict)
    # Rounded to 0.1° on the device (~11 km); used only for weather.
    lat_round: Mapped[float | None] = mapped_column(Float)
    lon_round: Mapped[float | None] = mapped_column(Float)
    change_seq: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class CustomTrigger(Base):
    __tablename__ = "custom_triggers"
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    id: Mapped[str] = mapped_column(String(100), primary_key=True)  # ASCII [A-Za-z0-9_-]
    name: Mapped[str] = mapped_column(String(200))
    category: Mapped[str] = mapped_column(String(50), default="other")
    icon: Mapped[str] = mapped_column(String(100), default="sun.max")
    archived: Mapped[bool] = mapped_column(Boolean, default=False)
    seq: Mapped[int] = mapped_column(Integer, default=0)
    server_updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class DiaryEntry(Base):
    __tablename__ = "diary_entries"
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    date: Mapped[date] = mapped_column(Date, primary_key=True)
    migraine: Mapped[int | None] = mapped_column(Integer)          # 0 / 1 / NULL (unknown)
    triggers: Mapped[dict] = mapped_column(JSON, default=dict)     # model values: id -> 0/1/None
    sources: Mapped[dict] = mapped_column(JSON, default=dict)      # id -> derived/manual/auto_confirmed/auto_edited
    raw: Mapped[dict] = mapped_column(JSON, default=dict)          # app inputs (sleep hours, …) for display
    client_updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    server_updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    seq: Mapped[int] = mapped_column(Integer, default=0)
    deleted: Mapped[bool] = mapped_column(Boolean, default=False)  # tombstone for sync


class Episode(Base):
    __tablename__ = "episodes"
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    ended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    pain: Mapped[int] = mapped_column(Integer)
    symptoms: Mapped[list] = mapped_column(JSON, default=list)
    location: Mapped[str] = mapped_column(String(100), default="")
    relief: Mapped[str] = mapped_column(String(50), default="ongoing")
    relief_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    notes: Mapped[str] = mapped_column(Text, default="")
    meds: Mapped[list] = mapped_column(JSON, default=list)
    client_updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    server_updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    seq: Mapped[int] = mapped_column(Integer, default=0)
    deleted: Mapped[bool] = mapped_column(Boolean, default=False)


class WeatherCache(Base):
    __tablename__ = "weather_cache"
    lat_round: Mapped[float] = mapped_column(Float, primary_key=True)
    lon_round: Mapped[float] = mapped_column(Float, primary_key=True)
    date: Mapped[date] = mapped_column(Date, primary_key=True)
    pressure_mean_hpa: Mapped[float | None] = mapped_column(Float)
    temp_mean_c: Mapped[float | None] = mapped_column(Float)
    fetched_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class ForecastSnapshot(Base):
    __tablename__ = "forecast_snapshots"
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    as_of_date: Mapped[date] = mapped_column(Date, primary_key=True)
    response: Mapped[dict] = mapped_column(JSON)
    model_sha: Mapped[str] = mapped_column(String(64))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
