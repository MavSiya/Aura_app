import uuid

from fastapi import APIRouter, Depends, Request, status
from sqlalchemy.orm import Session

from app.db.models import User
from app.deps import get_current_user, get_db
from app.schemas.users import Me, MeUpdate, UserCreate, UserCreated
from app.services import sync_service

router = APIRouter(tags=["users"])


def _me(user: User) -> Me:
    return Me(user_id=user.id, display_name=user.display_name, timezone=user.timezone,
              has_location=user.lat_round is not None, profile=user.profile or {})


@router.post("/users", status_code=status.HTTP_201_CREATED, response_model=UserCreated)
def register(body: UserCreate, db: Session = Depends(get_db)):
    """Mock sign-up: creates an anonymous user and returns its id (stored in the iOS Keychain)."""
    user = User(id=str(uuid.uuid4()), display_name=body.display_name, timezone=body.timezone, profile={})
    db.add(user)
    db.commit()
    return UserCreated(user_id=user.id)


@router.get("/me", response_model=Me)
def get_me(user: User = Depends(get_current_user)):
    return _me(user)


@router.patch("/me", response_model=Me)
def update_me(body: MeUpdate, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    if body.display_name is not None:
        user.display_name = body.display_name
    if body.timezone is not None:
        user.timezone = body.timezone
    if body.profile is not None:
        user.profile = body.profile
    if body.latitude is not None and body.longitude is not None:
        user.lat_round, user.lon_round = round(body.latitude, 1), round(body.longitude, 1)
    db.commit()
    return _me(user)


@router.delete("/account", status_code=status.HTTP_204_NO_CONTENT)
def delete_account(request: Request, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    user_id = user.id
    sync_service.delete_account(db, user)
    if request.app.state.model is not None:
        request.app.state.model.cache.clear(user_id)
