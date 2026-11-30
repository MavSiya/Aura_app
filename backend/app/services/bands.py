"""Personal risk bands (UI only; the model and its probabilities are unchanged).

The fixed bands (Low < 10 %, High >= 25 %) are scaled by how often this user
usually has a migraine compared with the population prior:

    usual  = the user's smoothed migraine-day rate at origin t, using the same
             Empirical Bayes + EWM formula v15.2 uses for its personal baseline
    factor = (usual / prior) ** exponent
    low    = clamp(band_low  * factor, 5 %, 30 %)
    high   = clamp(band_high * factor, 15 %, 50 %), at least low + 5 %

Before the user has >= 30 known days with >= 4 migraine and >= 4 migraine-free
days (the v16 rule), or when the user turned personal bands off, the fixed
bands apply. Thresholds at origin t only use outcomes up to t (causal).
See docs/PERSONAL_BANDS.md.
"""
import numpy as np
import pandas as pd
from scipy.special import expit, logit

from app.config import settings
from app.ml import pamp7_v15_2_optimized as pamp7
from app.ml import pamp7_v16_numeric as v16

LOW_RANGE = (0.05, 0.30)
HIGH_RANGE = (0.15, 0.50)
MIN_GAP = 0.05


def usual_rates(y: np.ndarray, prior: float) -> np.ndarray:
    """Smoothed personal migraine-day rate per origin (unknown days are skipped)."""
    count = np.cumsum(np.isfinite(y))
    events = np.nancumsum(y)
    eb = (events + pamp7.PERSONAL_PRIOR_STRENGTH * prior) / (count + pamp7.PERSONAL_PRIOR_STRENGTH)
    shift = pd.Series(logit(eb) - logit(prior)).ewm(halflife=pamp7.PERSONAL_HALF_LIFE, adjust=False).mean()
    return expit(logit(prior) + shift.to_numpy())


def thresholds(y: np.ndarray, prior: float, enabled: bool = True, exponent: float | None = None) -> list[dict]:
    """Band thresholds for every origin t = 0..len(y)-1."""
    exponent = settings.band_personal_exponent if exponent is None else exponent
    known = np.cumsum(np.isfinite(y))
    events = np.nancumsum(y).astype(int)
    non_events = known - events
    usual = usual_rates(y, prior)
    out = []
    for t in range(len(y)):
        ready = known[t] >= v16.MIN_KNOWN_DAYS and min(events[t], non_events[t]) >= v16.MIN_OUTCOMES
        personal = enabled and ready
        low, high = settings.band_low, settings.band_high
        if personal:
            factor = (usual[t] / prior) ** exponent
            low = float(np.clip(settings.band_low * factor, *LOW_RANGE))
            high = float(max(np.clip(settings.band_high * factor, *HIGH_RANGE), low + MIN_GAP))
        out.append({
            "low": low, "high": high,
            "status": "personal" if personal else "off" if not enabled else "learning",
            "usual_rate": float(usual[t]),
            "known_days": int(known[t]), "events": int(events[t]), "non_events": int(non_events[t]),
            "needed_days": v16.MIN_KNOWN_DAYS, "needed_events": v16.MIN_OUTCOMES,
        })
    return out


def band(p: float, t: dict | None = None) -> str:
    low, high = (t["low"], t["high"]) if t else (settings.band_low, settings.band_high)
    return "low" if p < low else "moderate" if p < high else "high"


def enabled_for(user) -> bool:
    return bool((user.profile or {}).get("personal_bands", True))
