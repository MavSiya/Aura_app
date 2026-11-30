import datetime as dt

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.orm import Session

from app.db.models import User
from app.deps import get_current_user, get_db
from app.schemas.diary import (
    DiaryEntryIn,
    DiaryEntryOut,
    EpisodeIn,
    EpisodeOut,
    SyncPull,
    TriggerCreate,
    TriggerOut,
    TriggerUpdate,
)
from app.services import sync_service

router = APIRouter(tags=["diary"])


@router.put("/diary/{day}", response_model=DiaryEntryOut)
def put_diary(day: dt.date, body: DiaryEntryIn, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    """Create or replace one day. Omit a trigger (or send null) when it is unknown — never send invented zeros."""
    return sync_service.put_diary(db, user, day, body)


@router.delete("/diary/{day}", status_code=status.HTTP_204_NO_CONTENT)
def delete_diary(day: dt.date, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    sync_service.delete_diary(db, user, day)


@router.get("/diary", response_model=SyncPull)
def pull(since_seq: int = Query(default=0, ge=0), user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    """Everything that changed after `since_seq` (including tombstones)."""
    return sync_service.pull(db, user, since_seq)


@router.post("/triggers", status_code=status.HTTP_201_CREATED, response_model=TriggerOut)
def create_trigger(body: TriggerCreate, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return sync_service.create_trigger(db, user, body)


@router.patch("/triggers/{trigger_id}", response_model=TriggerOut)
def update_trigger(trigger_id: str, body: TriggerUpdate, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return sync_service.update_trigger(db, user, trigger_id, body)


@router.put("/episodes/{episode_id}", response_model=EpisodeOut)
def put_episode(episode_id: str, body: EpisodeIn, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return sync_service.put_episode(db, user, episode_id, body)


@router.delete("/episodes/{episode_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_episode(episode_id: str, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    sync_service.delete_episode(db, user, episode_id)
