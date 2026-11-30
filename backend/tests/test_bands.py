"""Personal risk bands (app/services/bands.py)."""
import numpy as np
import pytest

from app.config import settings
from app.services import bands
from tests.conftest import TODAY, days_ago, put_day
from tests.test_acceptance import STD, forecast

PRIOR = 0.0735


def fill(client, user, days, every):
    """`days` logged days before today, a migraine every `every`-th day."""
    for i in range(1, days + 1):
        put_day(client, user, days_ago(i), int(i % every == 0), STD)


def history(client, user, days=60):
    return client.get(f"/v1/forecast/history?as_of={TODAY.isoformat()}&days={days}", headers=user).json()["points"]


def test_new_user_keeps_fixed_bands(client, user):
    limits = forecast(client, user)["band_thresholds"]
    assert (limits["low"], limits["high"]) == (settings.band_low, settings.band_high)
    assert limits["status"] == "learning" and limits["known_days"] == 0


def test_rule_needs_30_days_and_4_of_each_outcome():
    y = np.r_[np.ones(3), np.zeros(40)]
    assert bands.thresholds(y, PRIOR)[-1]["status"] == "learning"  # only 3 migraines
    y = np.r_[np.ones(4), np.zeros(25)]
    assert bands.thresholds(y, PRIOR)[-1]["status"] == "learning"  # 29 known days
    y = np.r_[np.ones(4), np.full(5, np.nan), np.zeros(26)]
    t = bands.thresholds(y, PRIOR)
    assert t[-1]["status"] == "personal" and t[-1]["known_days"] == 30
    assert t[-2]["status"] == "learning"


def test_frequent_user_gets_higher_rare_user_lower_thresholds():
    frequent = bands.thresholds(np.tile([1, 0, 0], 40).astype(float), PRIOR)[-1]
    rare = bands.thresholds(np.r_[np.zeros(115), np.ones(5)][np.random.default_rng(1).permutation(120)], PRIOR)[-1]
    assert frequent["high"] > settings.band_high and frequent["low"] > settings.band_low
    assert rare["high"] < settings.band_high and rare["low"] < settings.band_low


@pytest.mark.parametrize("y", [np.ones(60), np.r_[np.ones(4), np.zeros(200)]])
def test_clamps_and_gap(y):
    y = y.astype(float)
    y[:4], y[4:8] = 1, 0
    for k in (0.5, 1.0, 2.0):
        t = bands.thresholds(y, PRIOR, exponent=k)[-1]
        assert bands.LOW_RANGE[0] <= t["low"] <= bands.LOW_RANGE[1]
        assert bands.HIGH_RANGE[0] <= t["high"] <= bands.HIGH_RANGE[1] + bands.MIN_GAP
        assert t["high"] - t["low"] >= bands.MIN_GAP - 1e-12


def test_thresholds_are_causal():
    y = np.tile([1.0, 0, 0, 0], 20)
    full = bands.thresholds(y, PRIOR)
    changed = y.copy()
    changed[50:] = 1
    assert bands.thresholds(changed, PRIOR)[:50] == full[:50]


def test_forecast_and_history_use_personal_bands(client, user):
    fill(client, user, 60, 2)  # a migraine every other day
    f = forecast(client, user)
    limits = f["band_thresholds"]
    assert limits["status"] == "personal" and limits["high"] > settings.band_high
    for d in f["days"]:
        assert d["band"] == bands.band(d["probability"], limits)

    points = history(client, user)
    assert points[-1]["high_threshold"] == pytest.approx(forecast(client, user, days_ago(1))["band_thresholds"]["high"])
    assert points[0]["high_threshold"] == settings.band_high  # still learning back then
    for p in points:
        expected = "low" if p["probability"] < p["low_threshold"] else "moderate" if p["probability"] < p["high_threshold"] else "high"
        assert p["band"] == expected


def test_user_can_turn_personal_bands_off(client, user):
    fill(client, user, 60, 2)
    assert client.patch("/v1/me", json={"profile": {"personal_bands": False}}, headers=user).status_code == 200
    limits = forecast(client, user)["band_thresholds"]
    assert limits["status"] == "off" and (limits["low"], limits["high"]) == (settings.band_low, settings.band_high)
    assert {p["high_threshold"] for p in history(client, user)} == {settings.band_high}


def test_server_switch_gives_fixed_bands(client, user, monkeypatch):
    fill(client, user, 60, 2)
    monkeypatch.setattr(settings, "personal_bands_enabled", False)
    limits = forecast(client, user)["band_thresholds"]
    assert limits["status"] == "fixed" and limits["high"] == settings.band_high
