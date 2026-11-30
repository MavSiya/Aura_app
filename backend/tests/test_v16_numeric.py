"""v16 numeric personalisation: equivalence with v15.2, activation and the safety check."""
from datetime import date, timedelta

import numpy as np
import pytest

from app.ml import pamp7_v16_numeric as v16
from scripts.evaluate_v16 import frame, simulate_user
from tests.conftest import TODAY, put_day


@pytest.fixture(scope="module")
def lm(client):
    return client.app.state.model


def run(lm, payload, values):
    raw = lm.cache.forecast({**payload, "patient_id": "t"})
    base = [d["daily_migraine_probability"] for d in raw["forecast"]]
    return base, v16.adjust(lm.model, frame(payload), raw, values)


def probs(out):
    return [d["daily_migraine_probability"] for d in out["forecast"]]


def test_without_numeric_values_output_is_exactly_v15(lm):
    payload, _ = simulate_user(np.random.default_rng(1), days=90)
    base, out = run(lm, payload, {})
    assert probs(out) == base
    assert {v["status"] for v in out["numeric"]["variables"]} == {"learning"}


def test_too_little_numeric_data_is_still_v15(lm):
    payload, values = simulate_user(np.random.default_rng(2), days=25, stress_effect=1.5)
    base, out = run(lm, payload, values)
    assert probs(out) == base
    stress = next(v for v in out["numeric"]["variables"] if v["id"] == "stress_level")
    assert stress["status"] == "learning" and 0 < stress["known_days"] < v16.MIN_KNOWN_DAYS


def test_invalid_values_are_ignored():
    for bad in (-1, 25, True, "7", float("nan"), None):
        assert not v16.valid("sleep_hours", bad)
    assert not v16.valid("stress_level", 5)
    assert v16.valid("sleep_hours", 7.5) and v16.valid("stress_level", 0)


def test_strong_personal_effect_activates_with_the_right_direction(lm):
    payload, values = simulate_user(np.random.default_rng(5), days=200, sleep_effect=1.2, stress_effect=1.2)
    base, out = run(lm, payload, values)
    by_id = {v["id"]: v for v in out["numeric"]["variables"]}
    active = [v for v in by_id.values() if v["status"] == "active"]
    assert active, out["numeric"]["safety"]
    if by_id["stress_level"]["status"] == "active":
        assert by_id["stress_level"]["weight"] > 0  # more stress than usual -> higher risk
    if by_id["sleep_hours"]["status"] == "active":
        assert by_id["sleep_hours"]["weight"] < 0  # more sleep than usual -> lower risk
    check = out["numeric"]["safety"]["1"]
    assert check["numeric_log_loss"] <= check["binary_log_loss"] - v16.MIN_GAIN
    for b, p, a in zip(base, probs(out), out["numeric"]["audit"].values()):
        assert abs(v16.logit(p) - v16.logit(b) - a["delta"]) < 1e-9 and abs(a["delta"]) <= v16.CLIP


def test_no_effect_users_rarely_activate(lm):
    rng = np.random.default_rng(11)
    statuses = []
    for _ in range(8):
        payload, values = simulate_user(rng, days=180)
        _, out = run(lm, payload, values)
        statuses += [v["status"] for v in out["numeric"]["variables"]]
    assert statuses.count("active") <= 2


def test_api_reports_status_and_history_matches_forecast(client, user):
    payload, values = simulate_user(np.random.default_rng(5), days=120, sleep_effect=1.2, stress_effect=1.2,
                                    end=TODAY.isoformat())
    for r in payload["diary"]:
        day = date.fromisoformat(r["date"])
        assert put_day(client, user, day, r["migraine"], r["triggers"], raw=values[r["date"]]).status_code == 200
    f = client.get(f"/v1/forecast?as_of={TODAY}", headers=user).json()
    assert [n["id"] for n in f["numeric_personalization"]] == ["sleep_hours", "stress_level"]
    for n in f["numeric_personalization"]:
        assert n["needed_days"] == 30 and n["needed_events"] == 4 and n["known_days"] > 30
        assert (n["direction"] is None) == (n["status"] != "active")
    points = client.get(f"/v1/forecast/history?as_of={TODAY}&days=30", headers=user).json()["points"]
    yesterday = client.get(f"/v1/forecast?as_of={TODAY - timedelta(days=1)}", headers=user).json()
    assert abs(points[-1]["probability"] - yesterday["days"][0]["probability"]) < 1e-12
