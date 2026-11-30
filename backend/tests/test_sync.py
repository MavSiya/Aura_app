from datetime import datetime, timedelta, timezone

from tests.conftest import TODAY, days_ago, new_id, put_day


def ts(minutes):
    return (datetime(2026, 1, 1, tzinfo=timezone.utc) + timedelta(minutes=minutes)).isoformat()


def test_last_write_wins(client, user):
    assert put_day(client, user, TODAY, 1, ts=ts(10)).json()["applied"] is True
    stale = put_day(client, user, TODAY, 0, ts=ts(5))
    assert stale.status_code == 200 and stale.json()["migraine"] == 1 and stale.json()["applied"] is False
    newer = put_day(client, user, TODAY, 0, ts=ts(20)).json()
    assert newer["migraine"] == 0 and newer["applied"] is True


def test_pull_since_seq_and_tombstones(client, user):
    put_day(client, user, days_ago(1), 0)
    first = client.get("/v1/diary", headers=user).json()
    assert len(first["entries"]) == 1
    seq = first["latest_seq"]
    assert client.get(f"/v1/diary?since_seq={seq}", headers=user).json()["entries"] == []
    client.delete(f"/v1/diary/{days_ago(1).isoformat()}", headers=user)
    changed = client.get(f"/v1/diary?since_seq={seq}", headers=user).json()
    assert changed["entries"][0]["deleted"] is True


def test_requested_trigger_id_is_idempotent(client, user):
    a = client.post("/v1/triggers", json={"name": "Dehydration", "id": "dehydration"}, headers=user)
    b = client.post("/v1/triggers", json={"name": "Dehydration", "id": "dehydration"}, headers=user)
    assert a.status_code == b.status_code == 201 and a.json()["id"] == b.json()["id"] == "dehydration"
    assert put_day(client, user, TODAY, 0, {"dehydration": 1}).status_code == 200


def test_archived_trigger_is_rejected_in_new_entries(client, user):
    tid = client.post("/v1/triggers", json={"name": "Old"}, headers=user).json()["id"]
    client.patch(f"/v1/triggers/{tid}", json={"archived": True}, headers=user)
    assert put_day(client, user, TODAY, 0, {tid: 1}).status_code == 422


def test_episode_roundtrip(client, user):
    eid = new_id()
    body = {"started_at": "2026-11-20T08:00:00+02:00", "pain": 7, "symptoms": ["Nausea"],
            "meds": [{"name": "Ibuprofen", "dosage": "400mg", "taken_at": "2026-11-20T09:00:00+02:00"}],
            "client_updated_at": ts(1)}
    r = client.put(f"/v1/episodes/{eid}", json=body, headers=user)
    assert r.status_code == 200 and r.json()["meds"][0]["name"] == "Ibuprofen"
    stale = client.put(f"/v1/episodes/{eid}", json={**body, "pain": 2, "client_updated_at": ts(0)}, headers=user)
    assert stale.json()["applied"] is False and stale.json()["pain"] == 7
    assert client.put("/v1/episodes/not-a-uuid", json=body, headers=user).status_code == 422
    client.delete(f"/v1/episodes/{eid}", headers=user)
    assert client.get("/v1/diary", headers=user).json()["episodes"][0]["deleted"] is True
