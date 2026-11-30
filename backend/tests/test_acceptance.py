"""Acceptance table from PAMP7_v15_2_iOS_passport.docx §7."""
from datetime import timedelta

from tests.conftest import TODAY, days_ago, new_id, put_day

STD = {"stress": 1, "oversleep": 0, "sleep_deprivation": 1}


def forecast(client, user, as_of=TODAY):
    r = client.get(f"/v1/forecast?as_of={as_of.isoformat()}", headers=user)
    assert r.status_code == 200, r.text
    return r.json()


def test_empty_diary_is_population(client, user):
    f = forecast(client, user)
    assert f["mode"] == "population"
    assert [d["date"] for d in f["days"]] == [(TODAY + timedelta(days=h)).isoformat() for h in range(1, 8)]
    assert all(0 < d["probability"] < 1 for d in f["days"])
    assert f["model"]["clinical_validation"] is False


def test_gaps_stay_unknown(client):
    for gap in (1, 3, 30):
        user = {"X-User-Id": client.post("/v1/users", json={}).json()["user_id"]}
        put_day(client, user, days_ago(gap), 0, STD)
        f = forecast(client, user)
        assert f["mode"] == "history"
        assert f["days_since_last_record"] == gap
        assert f["last_observed_date"] == days_ago(gap).isoformat()


def test_partial_triggers_and_null_migraine(client, user):
    put_day(client, user, TODAY, None, {"stress": 1})
    f = forecast(client, user)
    assert f["mode"] == "history" and f["migraine_today"] is None and len(f["days"]) == 7


def test_migraine_today(client, user):
    put_day(client, user, TODAY, 1, STD)
    f = forecast(client, user)
    assert f["migraine_today"] == 1 and len(f["days"]) == 7


def test_new_custom_trigger_without_history_has_no_effect(client, user):
    for i in range(10):
        put_day(client, user, days_ago(i), i % 3 == 0 and 1 or 0, STD)
    before = forecast(client, user)
    tid = client.post("/v1/triggers", json={"name": "Screen time"}, headers=user).json()["id"]
    after = forecast(client, user)
    assert [d["probability"] for d in before["days"]] == [d["probability"] for d in after["days"]]
    assert after["custom_triggers"][0]["id"] == tid and after["custom_triggers"][0]["status"] == "learning"


def test_validation_errors_are_422(client, user):
    assert put_day(client, user, TODAY, 2).status_code == 422
    assert put_day(client, user, TODAY, 0, {"not_a_trigger": 1}).status_code == 422
    r = put_day(client, user, TODAY, 0, {"stress": 5})
    assert r.status_code == 422 and r.json()["code"] == "INVALID_REQUEST"
    assert client.put("/v1/diary/2026-13-45", json={"client_updated_at": "2026-01-01T00:00:00Z"}, headers=user).status_code == 422
    assert client.post("/v1/triggers", json={"name": "x", "id": "stress"}, headers=user).status_code == 422
    assert client.post("/v1/triggers", json={"name": "x", "id": "bad id!"}, headers=user).status_code == 422


def test_future_dates_rejected(client, user):
    r = put_day(client, user, TODAY + timedelta(days=5), 0)
    assert r.status_code == 422 and r.json()["code"] == "INVALID_DIARY"
    assert client.get(f"/v1/forecast?as_of={(TODAY + timedelta(days=5)).isoformat()}", headers=user).status_code == 422


def test_edit_changes_result_and_repeat_is_stable(client, user):
    for i in range(14):
        put_day(client, user, days_ago(i), 0, STD)
    a, b = forecast(client, user), forecast(client, user)
    assert a["days"] == b["days"]
    put_day(client, user, TODAY, 1, STD)
    assert forecast(client, user)["days"] != a["days"]


def test_users_are_isolated(client, user):
    other = {"X-User-Id": client.post("/v1/users", json={}).json()["user_id"]}
    put_day(client, user, TODAY, 1, STD)
    assert client.get("/v1/diary", headers=other).json()["entries"] == []
    assert forecast(client, other)["mode"] == "population"
    tid = client.post("/v1/triggers", json={"name": "Mine"}, headers=user).json()["id"]
    assert client.patch(f"/v1/triggers/{tid}", json={"name": "Stolen"}, headers=other).status_code == 404


def test_auth_required(client):
    assert client.get("/v1/me").status_code == 401
    assert client.get("/v1/me", headers={"X-User-Id": new_id()}).status_code == 401


def test_delete_account_clears_everything(client, user):
    put_day(client, user, TODAY, 1, STD)
    forecast(client, user)
    assert client.delete("/v1/account", headers=user).status_code == 204
    assert client.get("/v1/me", headers=user).status_code == 401
    cache = client.app.state.model.cache
    assert not any(key[0] == user["X-User-Id"] for key in cache._cache)


def test_bands_and_peak(client, user):
    for i in range(20):
        put_day(client, user, days_ago(i), 1 if i % 2 else 0, STD)
    f = forecast(client, user)
    for d in f["days"]:
        p = d["probability"]
        assert d["band"] == ("low" if p < .10 else "moderate" if p < .25 else "high")
    assert f["peak_day"] == max(f["days"], key=lambda d: d["probability"])["date"]
    assert all(e["direction"] in ("raises", "lowers") for e in f["explanations"])


def test_history_matches_live_forecast(client, user):
    for i in range(1, 40):
        put_day(client, user, days_ago(i), 1 if i % 5 == 0 else 0, STD)
    points = client.get(f"/v1/forecast/history?as_of={TODAY.isoformat()}&days=30", headers=user).json()["points"]
    assert len(points) == 30 and points[-1]["date"] == TODAY.isoformat()
    # The last point is the h=1 forecast that was made yesterday.
    yesterday = forecast(client, user, days_ago(1))
    assert abs(points[-1]["probability"] - yesterday["days"][0]["probability"]) < 1e-12


def test_explanations_only_name_logged_triggers(client, user):
    for i in range(8, -1, -1):
        put_day(client, user, days_ago(i), int(i == 3), {"stress": i % 2, "sleep_deprivation": int(i < 2)})
    f = forecast(client, user)
    assert f["explanations"], "expected at least one explanation"
    assert {e["trigger"] for e in f["explanations"]} <= {"stress", "sleep_deprivation"}
