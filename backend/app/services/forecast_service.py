"""Builds the PAMP-7 payload from the user's stored diary and shapes the response.

Flow: DB rows -> canonical payload -> ForecastCache.forecast (forecast_ios, v15.2) ->
v16 numeric sleep/stress adjustment -> personal bands + explanations + custom-trigger status -> snapshot saved -> response.
"""
from datetime import date, timedelta

import numpy as np
import pandas as pd
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import settings
from app.db.models import CustomTrigger, DiaryEntry, ForecastSnapshot, User, utcnow
from app.ml import explain
from app.ml import pamp7_v15_2_optimized as pamp7
from app.ml import pamp7_v16_numeric as v16
from app.ml.loader import LoadedModel
from app.services import bands

TRIGGER_LABELS = {
    "stress": "Stress", "oversleep": "Oversleeping", "sleep_deprivation": "Poor sleep",
    "exercise": "Intense exercise", "fatigue": "Fatigue", "hormonal_change": "Hormonal changes",
    "emotional_change": "Emotional changes", "weather_change": "Weather change", "sunlight": "Bright sunlight",
    "noise": "Noise", "odor": "Strong odors", "alcohol": "Alcohol", "fasting": "Skipped meals",
    "overeating": "Overeating", "cheese_chocolate": "Cheese / chocolate", "caffeine": "Caffeine",
    "smoking": "Smoking", "traveling": "Travel",
    "sleep_hours": "Sleep hours", "stress_level": "Stress level",
}
# Activation rule of the personal module (Rozdil 2, §2.3).
MIN_STATE_DAYS, MIN_OUTCOMES = 8, 4


def band_thresholds(user: User, g: pd.DataFrame, lm: LoadedModel) -> list[dict]:
    """Per-origin band thresholds (fixed until the personal rule holds, or if turned off)."""
    enabled = settings.personal_bands_enabled and bands.enabled_for(user)
    limits = bands.thresholds(g.migraine.to_numpy(float), lm.model.prior, enabled)
    if not settings.personal_bands_enabled:  # switched off server-wide, not by the user
        for t in limits:
            t["status"] = "fixed"
    return limits


def _load(db: Session, user: User, as_of: date) -> tuple[list[DiaryEntry], dict[str, CustomTrigger]]:
    triggers = {t.id: t for t in db.scalars(select(CustomTrigger).where(CustomTrigger.user_id == user.id, CustomTrigger.archived.is_(False)))}
    entries = list(db.scalars(select(DiaryEntry).where(
        DiaryEntry.user_id == user.id, DiaryEntry.deleted.is_(False), DiaryEntry.date <= as_of).order_by(DiaryEntry.date)))
    return entries, triggers


def build_payload(user: User, as_of: date, entries: list[DiaryEntry], custom_ids: list[str]) -> dict:
    """Canonical forecast_ios payload. Only known values are sent; missing days stay missing."""
    allowed = set(pamp7.TRIGGERS) | set(custom_ids)
    diary = [{"date": e.date.isoformat(), "migraine": e.migraine,
              "triggers": {k: v for k, v in e.triggers.items() if k in allowed and v is not None}}
             for e in entries]
    return {"patient_id": user.id, "as_of_date": as_of.isoformat(), "custom_trigger_ids": sorted(custom_ids), "diary": diary}


def numeric_values(entries: list[DiaryEntry]) -> dict[str, dict]:
    """Raw sleep hours / stress level per day (v16 inputs); invalid or missing values are dropped."""
    out = {}
    for e in entries:
        raw = e.raw or {}
        vals = {c: raw.get(c) for c in v16.NUMERIC if v16.valid(c, raw.get(c))}
        if vals:
            out[e.date.isoformat()] = vals
    return out


def calendar_frame(payload: dict) -> pd.DataFrame:
    """Same calendar frame forecast_ios builds internally (custom columns prefixed 'custom__')."""
    ids = payload["custom_trigger_ids"]
    cols = ["migraine"] + pamp7.TRIGGERS + ["custom__" + c for c in ids]
    end = pd.Timestamp(payload["as_of_date"])
    rows = [{"date": pd.Timestamp(r["date"]), "migraine": r["migraine"],
             **{c: r["triggers"].get(c) for c in pamp7.TRIGGERS},
             **{"custom__" + c: r["triggers"].get(c) for c in ids}} for r in payload["diary"]]
    if not rows:
        rows = [{"date": end, **{c: None for c in cols}}]
    return pamp7.calendar(pd.DataFrame(rows), end)[cols].astype(float)


def forecast(db: Session, user: User, as_of: date, lm: LoadedModel) -> dict:
    entries, triggers = _load(db, user, as_of)
    payload = build_payload(user, as_of, entries, list(triggers))
    raw = lm.cache.forecast(payload)
    g = calendar_frame(payload)
    raw = v16.adjust(lm.model, g, raw, numeric_values(entries))
    limits = band_thresholds(user, g, lm)[-1]

    days = [{"date": d["date"], "probability": d["daily_migraine_probability"],
             "base_probability": d["base_daily_probability"], "band": bands.band(d["daily_migraine_probability"], limits)}
            for d in raw["forecast"]]
    peak = max(days, key=lambda d: d["probability"])["date"]

    contributions = {}
    if raw["mode"] != "population":
        frame = g[["migraine"] + pamp7.TRIGGERS]
        contributions = explain.logged_only(explain.population_contributions(lm.model, frame), frame)
    contributions.update(_custom_contributions(raw["custom"], g, triggers))
    contributions.update(_numeric_contributions(raw["numeric"]))
    explanations = [{"trigger": k, "label": TRIGGER_LABELS.get(k) or triggers[k].name,
                     "direction": "raises" if v > 0 else "lowers", "strength": explain.strength(v)}
                    for k, v in explain.rank(contributions)]

    response = {
        "as_of_date": raw["as_of_date"], "mode": raw["mode"],
        "last_observed_date": raw["last_observed_date"], "days_since_last_record": raw["days_since_last_record"],
        "migraine_today": raw["migraine_today"], "standard_signal_reliability": raw["standard_signal_reliability"],
        "days": days, "peak_day": peak, "explanations": explanations,
        "custom_triggers": _custom_status(raw["custom"], triggers),
        "numeric_personalization": _numeric_status(raw["numeric"]),
        "band_thresholds": limits,
        "model": {"name": lm.version, "sha": lm.sha256, "clinical_validation": False},
        "generated_at": utcnow().isoformat(),
    }
    _save_snapshot(db, user, as_of, response, lm.sha256)
    return response


def _custom_contributions(audit: dict, g: pd.DataFrame, triggers: dict) -> dict[str, float]:
    """weight * (today's value - personal mean), averaged over horizons; unknown today -> 0."""
    out: dict[str, float] = {}
    for tid in triggers:
        today = g["custom__" + tid].iloc[-1]
        if np.isnan(today):
            continue
        total = 0.0
        for h in audit.values():
            w = h["weights"].get(tid, 0.0)
            c = h["counts"].get(tid)
            if w and c and c["present"] + c["absent"]:
                total += w * (today - c["present"] / (c["present"] + c["absent"]))
        if total:
            out[tid] = total / len(audit)
    return out


def _numeric_contributions(numeric: dict) -> dict[str, float]:
    """weight * today's personal z-score, averaged over horizons (0 where not active)."""
    audit = numeric["audit"].values()
    out = {}
    for c in v16.NUMERIC:
        total = sum(a["weights"].get(c, 0.0) * a["current_z"].get(c, 0.0) for a in audit)
        if total:
            out[c] = total / len(audit)
    return out


def _numeric_status(numeric: dict) -> list[dict]:
    result = []
    for v in numeric["variables"]:
        w = v["weight"]  # h = 1 weight per personal SD; None unless active
        result.append({"id": v["id"], "label": TRIGGER_LABELS[v["id"]], "status": v["status"],
                       "known_days": v["known_days"], "needed_days": v16.MIN_KNOWN_DAYS,
                       "events": v["events"], "non_events": v["non_events"], "needed_events": v16.MIN_OUTCOMES,
                       "direction": None if w is None else "raises" if w > 0 else "lowers",
                       "strength": None if w is None else explain.strength(w)})
    return result


def _custom_status(audit: dict, triggers: dict) -> list[dict]:
    h1 = audit.get("1", {})
    result = []
    for tid, t in sorted(triggers.items()):
        c = h1.get("counts", {}).get(tid, {"absent": 0, "present": 0, "events": 0, "non_events": 0})
        active = min(c["absent"], c["present"]) >= MIN_STATE_DAYS and min(c["events"], c["non_events"]) >= MIN_OUTCOMES
        result.append({"id": tid, "name": t.name, "status": "active" if active else "learning", **c})
    return result


def history(db: Session, user: User, as_of: date, days: int, lm: LoadedModel) -> list[dict]:
    """The h=1 risk the app would have shown for each of the last `days` dates.
    The model is causal, so prediction made at t only uses data up to t."""
    entries, triggers = _load(db, user, as_of)
    if not entries:
        return []
    payload = build_payload(user, as_of, entries, list(triggers))
    g = calendar_frame(payload)
    custom = ["custom__" + c for c in payload["custom_trigger_ids"]]
    population = lm.model.population(g)  # rows only depend on the past -> safe to slice
    origins = range(max(0, len(g) - days - 1), len(g) - 1)  # target date t+1 must be <= as_of
    numeric = v16.history_h1(lm.model, g, numeric_values(entries), origins)
    limits = band_thresholds(user, g, lm)  # row t only uses outcomes up to t
    points = []
    for t in origins:
        p, _, _ = lm.model.predict(g.iloc[: t + 1], custom, latest_only=True, population=population[: t + 1])
        prob = float(v16.expit(v16.logit(p[-1, 0]) + numeric.get(t, 0.0)))
        target = (g.index[t] + timedelta(days=1)).date()
        points.append({"date": target, "probability": prob, "band": bands.band(prob, limits[t]),
                       "low_threshold": limits[t]["low"], "high_threshold": limits[t]["high"]})
    return points[-days:]


def _save_snapshot(db: Session, user: User, as_of: date, response: dict, sha: str) -> None:
    snap = db.get(ForecastSnapshot, (user.id, as_of)) or ForecastSnapshot(user_id=user.id, as_of_date=as_of)
    snap.response, snap.model_sha, snap.created_at = response, sha, utcnow()
    db.add(snap)
    db.commit()
