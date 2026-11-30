"""Suggests today's `weather_change` value from Open-Meteo.

The suggestion is only shown to the user; it reaches the model only after the
user confirms or edits it (sources.weather_change = auto_confirmed / auto_edited).
Rule: |Δ mean pressure| >= 6 hPa OR |Δ mean temperature| >= 7 °C vs. the previous day.
"""
from datetime import date, timedelta, timezone

import httpx
from sqlalchemy.orm import Session

from app.config import settings
from app.db.models import User, WeatherCache, utcnow


def suggestion(db: Session, user: User, day: date, client: httpx.Client | None = None) -> dict:
    if user.lat_round is None or user.lon_round is None:
        return _none(day, "No location shared; ask the user manually")
    try:
        today, yesterday = _daily(db, user.lat_round, user.lon_round, day, client)
    except (httpx.HTTPError, KeyError, ValueError):
        return _none(day, "Weather service unavailable; ask the user manually")
    if None in (today.pressure_mean_hpa, today.temp_mean_c, yesterday.pressure_mean_hpa, yesterday.temp_mean_c):
        return _none(day, "Weather data incomplete; ask the user manually")
    dp = today.pressure_mean_hpa - yesterday.pressure_mean_hpa
    dt = today.temp_mean_c - yesterday.temp_mean_c
    changed = abs(dp) >= settings.weather_pressure_delta_hpa or abs(dt) >= settings.weather_temp_delta_c
    return {
        "date": day, "suggested": int(changed), "source": "open-meteo",
        "evidence": {"pressure_delta_hpa": round(dp, 1), "temp_delta_c": round(dt, 1),
                     "pressure_today_hpa": round(today.pressure_mean_hpa, 1), "temp_today_c": round(today.temp_mean_c, 1)},
        "reason": "Significant change vs. yesterday" if changed else "No significant change vs. yesterday",
    }


def _none(day: date, reason: str) -> dict:
    return {"date": day, "suggested": None, "evidence": None, "source": None, "reason": reason}


def _daily(db: Session, lat: float, lon: float, day: date, client: httpx.Client | None):
    prev = day - timedelta(days=1)
    cached = {d: db.get(WeatherCache, (lat, lon, d)) for d in (prev, day)}
    # Past days never change; today's values are refetched (forecast -> observation).
    if cached[prev] and cached[day] and (utcnow() - _aware(cached[day].fetched_at)).total_seconds() < 3600:
        return cached[day], cached[prev]
    params = {"latitude": lat, "longitude": lon, "hourly": "pressure_msl,temperature_2m",
              "start_date": prev.isoformat(), "end_date": day.isoformat(), "timezone": "auto"}
    own = client is None
    client = client or httpx.Client(timeout=settings.weather_timeout_s)
    try:
        r = client.get(settings.open_meteo_url, params=params)
        r.raise_for_status()
        hourly = r.json()["hourly"]
    finally:
        if own:
            client.close()
    result = {}
    for d in (prev, day):
        idx = [i for i, t in enumerate(hourly["time"]) if t.startswith(d.isoformat())]
        row = db.get(WeatherCache, (lat, lon, d)) or WeatherCache(lat_round=lat, lon_round=lon, date=d)
        row.pressure_mean_hpa = _mean(hourly["pressure_msl"], idx)
        row.temp_mean_c = _mean(hourly["temperature_2m"], idx)
        row.fetched_at = utcnow()
        db.add(row)
        result[d] = row
    db.commit()
    return result[day], result[prev]


def _mean(values: list, idx: list[int]) -> float | None:
    xs = [values[i] for i in idx if values[i] is not None]
    return sum(xs) / len(xs) if xs else None


def _aware(dt):
    return dt if dt.tzinfo else dt.replace(tzinfo=timezone.utc)
