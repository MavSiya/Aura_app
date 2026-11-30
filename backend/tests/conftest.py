import uuid
from datetime import date, datetime, timedelta, timezone

import pytest
from fastapi.testclient import TestClient

from app.main import create_app


@pytest.fixture(scope="session")
def client(tmp_path_factory):
    db = tmp_path_factory.mktemp("db") / "test.db"
    with TestClient(create_app(f"sqlite:///{db}")) as c:
        yield c


@pytest.fixture
def user(client):
    """A fresh user; returns request headers."""
    r = client.post("/v1/users", json={"display_name": "Test", "timezone": "Europe/Kyiv"})
    assert r.status_code == 201
    return {"X-User-Id": r.json()["user_id"]}


TODAY = date.today()


def now():
    return datetime.now(timezone.utc).isoformat()


def put_day(client, headers, day, migraine=None, triggers=None, ts=None, **extra):
    body = {"migraine": migraine, "triggers": triggers or {}, "client_updated_at": ts or now(), **extra}
    return client.put(f"/v1/diary/{day.isoformat()}", json=body, headers=headers)


def days_ago(n):
    return TODAY - timedelta(days=n)


def new_id():
    return str(uuid.uuid4())
