
import httpx
import respx

from app.config import settings
from tests.conftest import TODAY


def hourly(day_prev, day, p_prev, p_today, t_prev, t_today):
    times = [f"{d}T{h:02d}:00" for d in (day_prev, day) for h in range(24)]
    return {"hourly": {"time": times, "pressure_msl": [p_prev] * 24 + [p_today] * 24,
                       "temperature_2m": [t_prev] * 24 + [t_today] * 24}}


def test_no_location_means_manual(client, user):
    r = client.get(f"/v1/weather/suggestion?date={TODAY}", headers=user).json()
    assert r["suggested"] is None and r["evidence"] is None


@respx.mock
def test_pressure_drop_suggests_change(client, user):
    client.patch("/v1/me", json={"latitude": 50.4501, "longitude": 30.5234}, headers=user)
    respx.get(settings.open_meteo_url).mock(return_value=httpx.Response(200, json=hourly("2026-11-27", "2026-11-28", 1015, 1008, 5, 4)))
    r = client.get("/v1/weather/suggestion?date=2026-11-28", headers=user).json()
    assert r["suggested"] == 1 and r["evidence"]["pressure_delta_hpa"] == -7.0 and r["source"] == "open-meteo"


@respx.mock
def test_small_change_suggests_none(client, user):
    client.patch("/v1/me", json={"latitude": 10.0, "longitude": 10.0}, headers=user)
    respx.get(settings.open_meteo_url).mock(return_value=httpx.Response(200, json=hourly("2026-11-25", "2026-11-26", 1015, 1012, 5, 9)))
    assert client.get("/v1/weather/suggestion?date=2026-11-26", headers=user).json()["suggested"] == 0


@respx.mock
def test_api_failure_falls_back(client, user):
    client.patch("/v1/me", json={"latitude": 20.0, "longitude": 20.0}, headers=user)
    respx.get(settings.open_meteo_url).mock(return_value=httpx.Response(500))
    r = client.get("/v1/weather/suggestion?date=2026-11-20", headers=user).json()
    assert r["suggested"] is None


def test_suggestion_is_not_written_to_diary(client, user):
    client.get(f"/v1/weather/suggestion?date={TODAY}", headers=user)
    assert client.get("/v1/diary", headers=user).json()["entries"] == []
