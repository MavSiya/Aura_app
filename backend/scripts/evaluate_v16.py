"""Evaluation of the v16 numeric personalisation (synthetic users, no patient data).

1. Equivalence: without numeric values v16 returns exactly the v15.2 forecast.
2. Simulation: users whose migraine risk depends on yesterday's sleep hours /
   stress level ("effect") and users where it does not ("null"). For each user we
   compare the walk-forward h=1 log-loss and Brier score of v15.2 vs v16 on days
   after activation, and how often v16 activates.

    python -m scripts.evaluate_v16 [--users 40] [--days 150]
"""
import argparse
import json
import time

import numpy as np
import pandas as pd
from scipy.special import expit, logit

from app.config import settings
from app.ml import pamp7_v15_2_optimized as pamp7
from app.ml import pamp7_v16_numeric as v16
from app.ml.loader import load_model

TRIGGER_RATES = {t: 0.06 for t in pamp7.TRIGGERS} | {"weather_change": 0.12, "fatigue": 0.15, "caffeine": 0.3}


def simulate_user(rng, days=150, sleep_effect=0.0, stress_effect=0.0, end="2026-11-29", base=-2.7):
    """One synthetic diary. Effects are log-odds per 1 h less sleep / per stress level,
    acting on the next day's migraine (3-day mean), on top of a small binary signal."""
    dates = pd.date_range(end=end, periods=days)
    sleep = np.clip(7.2 + rng.normal(0, 1.0, days), 3.5, 11)
    latent = np.zeros(days)
    for i in range(1, days):
        latent[i] = 0.6 * latent[i - 1] + rng.normal(0, 0.9)
    stress = np.clip(np.round(1.4 + latent), 0, 4).astype(int)
    s3 = pd.Series(7.2 - sleep).rolling(3, min_periods=1).mean().to_numpy()
    t3 = pd.Series(stress - 1.4).rolling(3, min_periods=1).mean().to_numpy()
    eta = base + sleep_effect * np.r_[0, s3[:-1]] + stress_effect * np.r_[0, t3[:-1]]
    migraine = (rng.random(days) < expit(eta)).astype(int)
    diary, values = [], {}
    for i, d in enumerate(dates):
        if rng.random() < 0.1:
            continue  # unlogged day
        trig = {t: int(rng.random() < r) for t, r in TRIGGER_RATES.items()}
        trig |= {"sleep_deprivation": int(sleep[i] < 6), "oversleep": int(sleep[i] > 9), "stress": int(stress[i] >= 3)}
        key = d.date().isoformat()
        diary.append({"date": key, "migraine": int(migraine[i]), "triggers": trig})
        values[key] = {"sleep_hours": round(float(sleep[i]) * 2) / 2, "stress_level": int(stress[i])}
    return {"patient_id": "sim", "as_of_date": end, "custom_trigger_ids": [], "diary": diary}, values


def frame(payload):
    rows = [{"date": pd.Timestamp(r["date"]), "migraine": r["migraine"], **{c: r["triggers"].get(c) for c in pamp7.TRIGGERS}}
            for r in payload["diary"]]
    return pamp7.calendar(pd.DataFrame(rows), pd.Timestamp(payload["as_of_date"]))[["migraine"] + pamp7.TRIGGERS].astype(float)


def walk_forward(model, payload, values):
    """h=1 predictions of v15.2 and v16 for every origin, with the safety-check decision available then."""
    g = frame(payload)
    p15, _, _ = model.predict(g, (), latest_only=False)  # causal: row t only uses data up to t
    origins = range(0, len(g) - 1)
    adj = v16.history_h1(model, g, values, origins)
    y = g.migraine.to_numpy(float)
    out = []
    for t in origins:
        if np.isfinite(y[t + 1]):
            a = p15[t, 0]
            b = float(expit(logit(a) + adj.get(t, 0.0)))
            out.append((y[t + 1], a, b, t in adj))
    return np.array(out, float)


def metrics(rows):
    y, a, b = rows[:, 0], np.clip(rows[:, 1], 1e-9, 1 - 1e-9), np.clip(rows[:, 2], 1e-9, 1 - 1e-9)
    ll = lambda p: float(-(y * np.log(p) + (1 - y) * np.log(1 - p)).mean())  # noqa: E731
    return {"n": len(y), "events": int(y.sum()), "log_loss_v15": ll(a), "log_loss_v16": ll(b),
            "brier_v15": float(((a - y) ** 2).mean()), "brier_v16": float(((b - y) ** 2).mean())}


def equivalence(model, cache, rng, n=20):
    worst = 0.0
    for i in range(n):
        payload, _ = simulate_user(rng, days=int(rng.integers(5, 120)))
        payload["patient_id"] = f"eq{i}"
        raw = cache.forecast(payload)
        base = [d["daily_migraine_probability"] for d in raw["forecast"]]
        out = v16.adjust(model, frame(payload), raw, {})
        worst = max(worst, max(abs(x - d["daily_migraine_probability"]) for x, d in zip(base, out["forecast"])))
    return worst


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--users", type=int, default=40)
    ap.add_argument("--days", type=int, default=150)
    ap.add_argument("--seed", type=int, default=16)
    args = ap.parse_args()
    lm = load_model(settings.model_dir, settings.model_sha256)
    rng = np.random.default_rng(args.seed)
    report = {"equivalence_max_abs_diff": equivalence(lm.model, lm.cache, rng)}
    scenarios = {"null": (0.0, 0.0), "sleep": (0.6, 0.0), "stress": (0.0, 0.6), "both": (0.45, 0.45), "strong": (1.2, 1.2)}
    started = time.perf_counter()
    for name, (se, te) in scenarios.items():
        rows, active_users, after = [], 0, []
        for _ in range(args.users):
            payload, values = simulate_user(rng, args.days, se, te)
            r = walk_forward(lm.model, payload, values)
            rows.append(r)
            if r[:, 3].any():
                active_users += 1
                first = int(np.argmax(r[:, 3]))
                after.append(r[first:])
        allrows = np.vstack(rows)
        report[name] = {"users": args.users, "activated_users": active_users,
                        "all_days": metrics(allrows),
                        "after_activation": metrics(np.vstack(after)) if after else None}
    report["seconds"] = round(time.perf_counter() - started, 1)
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
