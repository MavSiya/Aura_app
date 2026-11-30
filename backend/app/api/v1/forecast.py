import datetime as dt

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.db.models import User
from app.deps import get_current_user, get_db, get_model
from app.errors import invalid
from app.ml.loader import LoadedModel
from app.schemas.forecast import ForecastHistory, ForecastResponse, WeatherSuggestion
from app.services import forecast_service, sync_service, weather_service

router = APIRouter(tags=["forecast"])


def _check_as_of(user: User, as_of: dt.date) -> None:
    if as_of > sync_service.user_today(user) + dt.timedelta(days=1):
        raise invalid("as_of is in the future", "INVALID_DATE")


@router.get("/forecast", response_model=ForecastResponse)
def get_forecast(as_of: dt.date = Query(description="User's local date, YYYY-MM-DD"),
                 user: User = Depends(get_current_user), db: Session = Depends(get_db),
                 lm: LoadedModel = Depends(get_model)):
    """7 daily migraine probabilities for as_of+1 … as_of+7. Do not sum them."""
    _check_as_of(user, as_of)
    return forecast_service.forecast(db, user, as_of, lm)


@router.get("/forecast/history", response_model=ForecastHistory)
def get_history(as_of: dt.date, days: int = Query(default=30, ge=1, le=90),
                user: User = Depends(get_current_user), db: Session = Depends(get_db),
                lm: LoadedModel = Depends(get_model)):
    _check_as_of(user, as_of)
    return {"points": forecast_service.history(db, user, as_of, days, lm)}


@router.get("/weather/suggestion", response_model=WeatherSuggestion)
def get_weather(date: dt.date, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    """Pre-filled weather_change value for the confirmation card. Not stored in the diary."""
    return weather_service.suggestion(db, user, date)
