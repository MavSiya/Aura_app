"""Diary, custom trigger and episode writes + sync pulls.

Rules:
- Writes are idempotent (PUT by date / id). Last write wins on client_updated_at;
  an older write is ignored and the current server copy is returned.
- Every write bumps the owner's change counter and stamps the row with it (`seq`).
- Deletes are tombstones so other devices learn about them on pull.
"""
import re
import uuid
from datetime import date, datetime, timedelta, timezone
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import settings
from app.db.models import CustomTrigger, DiaryEntry, Episode, User, utcnow
from app.errors import ApiError, invalid, not_found
from app.ml.pamp7_v15_2_optimized import TRIGGERS
from app.schemas.diary import DiaryEntryIn, EpisodeIn, TriggerCreate, TriggerUpdate

STANDARD = set(TRIGGERS)


def _next_seq(db: Session, user: User) -> int:
    user.change_seq += 1
    return user.change_seq


def user_today(user: User) -> date:
    try:
        return datetime.now(ZoneInfo(user.timezone)).date()
    except (ZoneInfoNotFoundError, ValueError):
        return datetime.now().date()


def active_trigger_ids(db: Session, user: User) -> list[str]:
    rows = db.scalars(select(CustomTrigger.id).where(CustomTrigger.user_id == user.id, CustomTrigger.archived.is_(False)))
    return sorted(rows)


# ---- diary ---------------------------------------------------------------

def put_diary(db: Session, user: User, day: date, body: DiaryEntryIn) -> DiaryEntry:
    if day > user_today(user) + timedelta(days=1):  # one day slack for time zones
        raise invalid("Diary date is in the future")
    allowed = STANDARD | set(active_trigger_ids(db, user))
    unknown = set(body.triggers) - allowed
    if unknown:
        raise invalid(f"Unknown trigger id(s): {', '.join(sorted(unknown))}")
    existing = db.get(DiaryEntry, (user.id, day))
    if existing is None:
        count = db.query(DiaryEntry).filter_by(user_id=user.id, deleted=False).count()
        if count >= settings.max_diary_days:
            raise ApiError(413, "PAYLOAD_TOO_LARGE", "Diary limit reached")
        existing = DiaryEntry(user_id=user.id, date=day)
        db.add(existing)
    elif existing.client_updated_at and _aware(existing.client_updated_at) > body.client_updated_at:
        existing.applied = False  # stale write loses; the response carries the stored version
        return existing
    existing.migraine = body.migraine
    existing.triggers = dict(body.triggers)
    existing.sources = dict(body.sources)
    existing.raw = body.raw
    existing.client_updated_at = body.client_updated_at
    existing.server_updated_at = utcnow()
    existing.deleted = False
    existing.seq = _next_seq(db, user)
    db.commit()
    return existing


def delete_diary(db: Session, user: User, day: date) -> None:
    entry = db.get(DiaryEntry, (user.id, day))
    if entry is None or entry.deleted:
        return
    entry.deleted = True
    entry.migraine, entry.triggers, entry.sources, entry.raw = None, {}, {}, {}
    entry.server_updated_at = utcnow()
    entry.seq = _next_seq(db, user)
    db.commit()


# ---- custom triggers -----------------------------------------------------

def _slug(name: str) -> str:
    base = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")[:80] or "trigger"
    return f"{base}-{uuid.uuid4().hex[:4]}"


def create_trigger(db: Session, user: User, body: TriggerCreate) -> CustomTrigger:
    count = db.query(CustomTrigger).filter_by(user_id=user.id, archived=False).count()
    if count >= settings.max_custom_triggers:
        raise ApiError(413, "PAYLOAD_TOO_LARGE", "Custom trigger limit reached")
    trigger_id = body.id or _slug(body.name)
    if trigger_id in STANDARD:
        raise invalid("Custom trigger id collides with a standard trigger", "INVALID_TRIGGER")
    existing = db.get(CustomTrigger, (user.id, trigger_id))
    if existing is not None:
        if body.id and not existing.archived:
            return existing  # idempotent create with a requested id (e.g. "dehydration")
        if not existing.archived:
            raise ApiError(409, "CONFLICT", "Trigger id already exists")
        existing.archived = False
        trigger = existing
    else:
        trigger = CustomTrigger(user_id=user.id, id=trigger_id)
        db.add(trigger)
    trigger.name, trigger.category, trigger.icon = body.name, body.category, body.icon
    trigger.server_updated_at = utcnow()
    trigger.seq = _next_seq(db, user)
    db.commit()
    return trigger


def update_trigger(db: Session, user: User, trigger_id: str, body: TriggerUpdate) -> CustomTrigger:
    trigger = db.get(CustomTrigger, (user.id, trigger_id))
    if trigger is None:
        raise not_found("Trigger")
    for field, value in body.model_dump(exclude_none=True).items():
        setattr(trigger, field, value)
    trigger.server_updated_at = utcnow()
    trigger.seq = _next_seq(db, user)
    db.commit()
    return trigger


# ---- episodes ------------------------------------------------------------

def put_episode(db: Session, user: User, episode_id: str, body: EpisodeIn) -> Episode:
    try:
        uuid.UUID(episode_id)
    except ValueError:
        raise invalid("Episode id must be a UUID", "INVALID_EPISODE")
    existing = db.get(Episode, (user.id, episode_id))
    if existing is None:
        existing = Episode(user_id=user.id, id=episode_id)
        db.add(existing)
    elif _aware(existing.client_updated_at) > body.client_updated_at:
        existing.applied = False  # stale write loses
        return existing
    data = body.model_dump(mode="json", exclude={"started_at", "ended_at", "relief_at", "client_updated_at"})
    for field, value in data.items():
        setattr(existing, field, value)
    existing.started_at, existing.ended_at, existing.relief_at = body.started_at, body.ended_at, body.relief_at
    existing.client_updated_at = body.client_updated_at
    existing.server_updated_at = utcnow()
    existing.deleted = False
    existing.seq = _next_seq(db, user)
    db.commit()
    return existing


def delete_episode(db: Session, user: User, episode_id: str) -> None:
    episode = db.get(Episode, (user.id, episode_id))
    if episode is None or episode.deleted:
        return
    episode.deleted = True
    episode.server_updated_at = utcnow()
    episode.seq = _next_seq(db, user)
    db.commit()


# ---- pull ----------------------------------------------------------------

def pull(db: Session, user: User, since_seq: int) -> dict:
    def rows(model):
        return list(db.scalars(select(model).where(model.user_id == user.id, model.seq > since_seq).order_by(model.seq)))
    return {"entries": rows(DiaryEntry), "triggers": rows(CustomTrigger), "episodes": rows(Episode), "latest_seq": user.change_seq}


def delete_account(db: Session, user: User) -> None:
    db.delete(user)  # rows cascade via foreign keys
    db.commit()


def _aware(dt: datetime) -> datetime:
    """SQLite returns naive datetimes; we always store UTC."""
    return dt if dt.tzinfo else dt.replace(tzinfo=timezone.utc)
