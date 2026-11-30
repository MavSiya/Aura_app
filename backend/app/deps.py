"""FastAPI dependencies: DB session, mock auth, model access, rate limit."""
import time
from collections import defaultdict, deque
from collections.abc import Iterator

from fastapi import Depends, Header, Request
from sqlalchemy.orm import Session

from app.config import settings
from app.db.models import User
from app.errors import ApiError
from app.ml.loader import LoadedModel


def get_db(request: Request) -> Iterator[Session]:
    with request.app.state.session_factory() as db:
        yield db


def get_model(request: Request) -> LoadedModel:
    model = request.app.state.model
    if model is None:
        raise ApiError(503, "MODEL_UNAVAILABLE", "Forecast model is not loaded")
    return model


_hits: dict[str, deque] = defaultdict(deque)


def get_current_user(x_user_id: str | None = Header(default=None), db: Session = Depends(get_db)) -> User:
    """MOCK AUTH: the device-generated UUID is the identity. Replace with JWT later —
    this is the only function that needs to change."""
    if not x_user_id:
        raise ApiError(401, "UNAUTHORIZED", "Missing X-User-Id header")
    user = db.get(User, x_user_id)
    if user is None:
        raise ApiError(401, "UNAUTHORIZED", "Unknown user")
    _rate_limit(user.id)
    return user


def _rate_limit(user_id: str) -> None:
    now, window = time.monotonic(), _hits[user_id]
    while window and now - window[0] > 60:
        window.popleft()
    if len(window) >= settings.rate_limit_per_minute:
        raise ApiError(429, "RATE_LIMITED", "Too many requests, slow down")
    window.append(now)
