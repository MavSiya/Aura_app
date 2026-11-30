"""Evaluation of personal risk bands (synthetic users, no patient data).

Users of four migraine-frequency groups get a diary with a sleep/stress signal
(scripts.evaluate_v16.simulate_user). For every origin t the h=1 forecast for
t+1 is banded with the fixed thresholds (10 % / 25 %) and with personal
thresholds for several exponents k. Only days where the personal rule is active
are scored (before that both are identical). "High" counts as an alarm.

    python -m scripts.evaluate_bands [--users 12] [--days 180]
"""
import argparse
import json
import time

import numpy as np
from scipy.special import expit, logit

from app.config import settings
from app.ml import pamp7_v16_numeric as v16
from app.ml.loader import load_model
from app.services import bands
from scripts.evaluate_v16 import frame, simulate_user

GROUPS = {"rare": -3.37, "typical": -2.2, "frequent": -1.0, "chronic": 0.0}  # base log-odds
EXPONENTS = [0.0, 0.5, 0.75, 1.0]  # 0 = fixed bands


def walk_forward(model, payload, values):
    """(y[t+1], h=1 probability at t, thresholds at t per k) for active, known days."""
    g = frame(payload)
    p, _, _ = model.predict(g, (), latest_only=False)
    origins = range(0, len(g) - 1)
    adj = v16.history_h1(model, g, values, origins)
    y = g.migraine.to_numpy(float)
    limits = {k: bands.thresholds(y, model.prior, True, k) for k in EXPONENTS}
    rows = []
    for t in origins:
        if np.isfinite(y[t + 1]) and limits[1.0][t]["status"] == "personal":
            prob = float(expit(logit(p[t, 0]) + adj.get(t, 0.0)))
            rows.append((y[t + 1], prob, {k: limits[k][t]["high"] for k in EXPONENTS}, limits[1.0][t]["usual_rate"]))
    return rows


def scores(rows, k):
    y = np.array([r[0] for r in rows])
    alarm = np.array([r[1] >= r[2][k] for r in rows])
    tp, fp = int((alarm & (y == 1)).sum()), int((alarm & (y == 0)).sum())
    events, non_events = int(y.sum()), int((y == 0).sum())
    sens = tp / events if events else float("nan")
    fpr = fp / non_events if non_events else float("nan")
    return {"days": len(y), "migraine_share": float(y.mean()), "high_share": float(alarm.mean()),
            "sensitivity": sens, "ppv": tp / alarm.sum() if alarm.sum() else float("nan"),
            "false_alarms_per_30d": 30 * fp / len(y), "youden_j": sens - fpr,
            "mean_high_threshold": float(np.mean([r[2][k] for r in rows]))}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--users", type=int, default=12)
    ap.add_argument("--days", type=int, default=180)
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--out", default="../docs/personal_bands_eval.json")
    args = ap.parse_args()
    model = load_model(settings.model_dir, settings.model_sha256).model
    rng = np.random.default_rng(args.seed)
    started = time.time()
    result = {"settings": vars(args), "groups": {}}
    for name, base in GROUPS.items():
        rows = []
        for _ in range(args.users):
            payload, values = simulate_user(rng, args.days, sleep_effect=0.5, stress_effect=0.5, base=base)
            rows += walk_forward(model, payload, values)
        result["groups"][name] = {"base_log_odds": base, "mean_usual_rate": float(np.mean([r[3] for r in rows])),
                                  "by_exponent": {str(k): scores(rows, k) for k in EXPONENTS}}
    result["mean_youden_j"] = {str(k): float(np.nanmean([g["by_exponent"][str(k)]["youden_j"] for g in result["groups"].values()]))
                               for k in EXPONENTS}
    result["seconds"] = round(time.time() - started, 1)
    print(json.dumps(result, indent=2))
    with open(args.out, "w") as f:
        json.dump(result, f, indent=2)


if __name__ == "__main__":
    main()
