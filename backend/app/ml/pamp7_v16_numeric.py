"""PAMP-7 v16: v15.2 plus a personal numeric adjustment for sleep hours and stress level.

The v15.2 model (pamp7_v15_2_optimized, unchanged) only sees binary triggers
(sleep_deprivation = sleep < 6 h, stress = level >= Tense, ...). v16 keeps that
forecast as the offset and, once a user has enough of their own data, adds

    logit p_h = logit p_h(v15.2) + sum_j w_hj * z_j

where z_j is the user's own standardised deviation of the 3-day mean of
sleep hours / stress level (0..4). The fit reuses the custom-trigger recipe of
v15.2: matured labels only (stop = t - h + 1), log-loss + 6||w||^2, L-BFGS-B
with bounds +-1, adjustment clipped to +-0.5.

Safeguards:
- activation per variable: >= 30 logged days with a matured outcome,
  >= 4 migraine and >= 4 migraine-free days among them, and the value varies;
- walk-forward safety check, per horizon: the numeric terms are used only if, on
  the user's own past (last 120 origins, only matured outcomes), they lowered the
  summed log-loss of the binary-only forecast by >= 1 nat over >= 20 predictions;
- with no numeric data (or nothing activated) the output is exactly v15.2.
"""
from itertools import combinations

import numpy as np
import pandas as pd
from scipy.optimize import minimize
from scipy.special import expit, logit

from app.ml import pamp7_v15_2_optimized as pamp7

VERSION = "PAMP-7 v16 numeric (v15.2 + personal sleep/stress)"
NUMERIC = ("sleep_hours", "stress_level")
RANGES = {"sleep_hours": (0.0, 24.0), "stress_level": (0.0, 4.0)}
SMOOTH_DAYS = 3
MIN_KNOWN_DAYS = 30
MIN_OUTCOMES = 4
MIN_EVAL = 20
MIN_GAIN = 1.0  # required drop of the summed walk-forward log-loss (nats); see docs/V16_NUMERIC.md
MAX_EVAL_ORIGINS = 120
L2, BOUND, CLIP = 6.0, 1.0, 0.5


def valid(name: str, value) -> bool:
    lo, hi = RANGES[name]
    return isinstance(value, (int, float)) and not isinstance(value, bool) and np.isfinite(value) and lo <= value <= hi


def numeric_frames(values: dict[str, dict], index: pd.DatetimeIndex) -> tuple[np.ndarray, np.ndarray]:
    """(smoothed values, logged mask), both shaped (days, len(NUMERIC)). NaN = not logged."""
    raw = pd.DataFrame(np.nan, index=index, columns=list(NUMERIC))
    for day, v in values.items():
        ts = pd.Timestamp(day)
        if ts in raw.index:
            for c in NUMERIC:
                if valid(c, v.get(c)):
                    raw.loc[ts, c] = float(v[c])
    smooth = raw.rolling(SMOOTH_DAYS, min_periods=1).mean()  # mean of the known values in the window
    return smooth.to_numpy(float), raw.notna().to_numpy()


def _fit(eta, z, y):
    def obj(w):
        v = eta + z @ w
        return (np.logaddexp(0, v) - y * v).sum() + L2 * np.dot(w, w), z.T @ (expit(v) - y) + 2 * L2 * w
    opt = minimize(obj, np.zeros(z.shape[1]), jac=True, method="L-BFGS-B", bounds=[(-BOUND, BOUND)] * z.shape[1])
    return opt.x if opt.success and np.isfinite(opt.x).all() else None


def horizon_step(base_eta, y, s, logged, t, h, subset=NUMERIC) -> dict:
    """Fit on pairs (t', y[t'+h]) with t' < t-h+1 and return the adjustment for origin t."""
    stop = t - h + 1
    out = {"counts": {c: {"known_days": 0, "events": 0, "non_events": 0} for c in NUMERIC},
           "eligible": [], "weights": {}, "current_z": {}, "delta": 0.0}
    if stop <= 0:
        return out
    yy = y[h:h + stop]
    ok = np.isfinite(yy)
    stats = {}
    for j, c in enumerate(NUMERIC):
        k = ok & logged[:stop, j]
        ev = int(yy[k].sum())
        out["counts"][c] = {"known_days": int(k.sum()), "events": ev, "non_events": int(k.sum()) - ev}
        vals = s[:stop, j][ok & np.isfinite(s[:stop, j])]
        if k.sum() >= MIN_KNOWN_DAYS and min(ev, int(k.sum()) - ev) >= MIN_OUTCOMES and vals.std() > 1e-6:
            out["eligible"].append(c)
            stats[j] = (vals.mean(), vals.std())
    use = [j for j in stats if NUMERIC[j] in subset]
    if not use:
        return out
    mu = np.array([stats[j][0] for j in use])
    sd = np.array([stats[j][1] for j in use])
    z = np.nan_to_num((s[:stop][ok][:, use] - mu) / sd, nan=0.0)
    w = _fit(base_eta[:stop, h - 1][ok], z, yy[ok])
    if w is None:
        return out
    cur = np.nan_to_num((s[t, use] - mu) / sd, nan=0.0)
    names = [NUMERIC[j] for j in use]
    out["weights"] = {c: float(v) for c, v in zip(names, w)}
    out["current_z"] = {c: float(v) for c, v in zip(names, cur)}
    out["delta"] = float(np.clip(cur @ w, -CLIP, CLIP))
    return out


class WalkForward:
    """Walk-forward predictions of one horizon for every candidate subset, so the
    safety check can be evaluated as of any date without refitting."""

    SUBSETS = [frozenset(c) for r in range(1, len(NUMERIC) + 1) for c in combinations(NUMERIC, r)]

    def __init__(self, base_eta, y, s, logged, h, origins):
        self.base_eta, self.y, self.h = base_eta, y, h
        self.delta = {S: {} for S in self.SUBSETS}
        for o in origins:
            full = horizon_step(base_eta, y, s, logged, o, h)
            fits = {frozenset(full["weights"]): full}
            for S in self.SUBSETS:
                key = S & set(full["eligible"])
                if key and key not in fits:
                    fits[key] = horizon_step(base_eta, y, s, logged, o, h, key)
                if key and fits[key]["weights"]:
                    self.delta[S][o] = fits[key]["delta"]

    def _origins(self, t):
        """Origins whose outcome y[o+h] had matured by t, newest MAX_EVAL_ORIGINS."""
        h = self.h
        return [o for o in range(max(0, t - h + 1 - MAX_EVAL_ORIGINS), t - h + 1) if np.isfinite(self.y[o + h])]

    def choose(self, t) -> tuple[frozenset, dict]:
        """Best subset as of t; empty when no subset beats binary-only by MIN_GAIN."""
        origins = self._origins(t)
        eta = np.array([self.base_eta[o, self.h - 1] for o in origins])
        yy = np.array([self.y[o + self.h] for o in origins])
        binary = float((np.logaddexp(0, eta) - yy * eta).sum()) if origins else 0.0
        best, report = frozenset(), {"evaluated": 0, "binary_log_loss": binary, "numeric_log_loss": binary, "by_subset": {}}
        for S in self.SUBSETS:
            v = eta + np.array([self.delta[S].get(o, 0.0) for o in origins])
            n = sum(o in self.delta[S] for o in origins)
            loss = float((np.logaddexp(0, v) - yy * v).sum()) if origins else 0.0
            report["by_subset"]["+".join(sorted(S))] = {"evaluated": n, "log_loss": loss}
            if n >= MIN_EVAL and loss < min(report["numeric_log_loss"], binary - MIN_GAIN) - 1e-9:
                best, report["numeric_log_loss"], report["evaluated"] = S, loss, n
        return best, report

    def evaluated(self, t, name) -> int:
        origins = self._origins(t)
        return max((sum(o in self.delta[S] for o in origins) for S in self.SUBSETS if name in S), default=0)


def base_eta(model, g) -> np.ndarray:
    """logit of the v15.2 personal baseline (population + Empirical Bayes shift) for every day."""
    base, _, _ = model.predict(g, (), latest_only=True)
    return logit(np.clip(base, 1e-9, 1 - 1e-9))


def has_values(values: dict[str, dict]) -> bool:
    return any(valid(c, v.get(c)) for v in values.values() for c in NUMERIC)


def adjust(model, g, raw: dict, values: dict[str, dict]) -> dict:
    """Apply the numeric adjustment to a forecast_ios result (in place) and attach `numeric`.
    Each horizon keeps its numeric terms only if they passed that horizon's safety check."""
    T = len(g) - 1
    s, logged = numeric_frames(values, g.index)
    y = g.migraine.to_numpy(float)
    eta = base_eta(model, g) if has_values(values) else None
    audit, safety, checks = {}, {}, {}
    for h in range(1, pamp7.H + 1):
        if eta is None:
            chosen, safety[str(h)] = frozenset(), {"evaluated": 0}
            step = horizon_step(np.zeros((len(g), pamp7.H)), y, s, logged, T, h, ())
        else:
            checks[h] = WalkForward(eta, y, s, logged, h, range(max(0, T - h + 1 - MAX_EVAL_ORIGINS), T - h + 1))
            chosen, safety[str(h)] = checks[h].choose(T)
            step = horizon_step(eta, y, s, logged, T, h, chosen)  # empty subset -> counts only, delta 0
        audit[str(h)] = step
        if step["delta"]:
            day = raw["forecast"][h - 1]
            day["daily_migraine_probability"] = float(expit(logit(day["daily_migraine_probability"]) + step["delta"]))
    # The status card describes tomorrow (h = 1), the forecast shown on Today.
    first = audit["1"]
    variables = []
    for c in NUMERIC:
        status = "learning"
        if c in first["weights"]:
            status = "active"
        elif c in first["eligible"] and checks and checks[1].evaluated(T, c) >= MIN_EVAL:
            status = "inactive"
        variables.append({"id": c, "status": status, **first["counts"][c], "weight": first["weights"].get(c)})
    raw["numeric"] = {"variables": variables, "audit": audit, "safety": safety}
    raw["model"] = VERSION
    return raw


def history_h1(model, g, values: dict[str, dict], targets) -> dict[int, float]:
    """Numeric log-odds adjustment of the h=1 forecast made at each origin t in `targets`,
    using the safety-check decision that was available at t."""
    targets = list(targets)
    if not has_values(values) or not targets:
        return {}
    s, logged = numeric_frames(values, g.index)
    y = g.migraine.to_numpy(float)
    wf = WalkForward(base_eta(model, g), y, s, logged, 1, range(max(0, min(targets) - MAX_EVAL_ORIGINS), max(targets) + 1))
    out = {}
    for t in targets:
        chosen, _ = wf.choose(t)
        if chosen and t in wf.delta[chosen]:
            out[t] = wf.delta[chosen][t]
    return out
