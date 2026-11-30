"""HTTP forecasts must equal calling the original model directly (demo.py scenarios)."""
import sys
from pathlib import Path

import numpy as np
import pytest

from app.ml import pamp7_v15_2_optimized as pamp7
from tests.conftest import put_day

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "PAMP7_Demo"))
demo = pytest.importorskip("demo")


@pytest.mark.parametrize("name", ["cold", "personal", "missing", "custom"])
def test_http_matches_model(client, user, name):
    payload = demo.scenarios()[name]
    for cid in payload["custom_trigger_ids"]:
        assert client.post("/v1/triggers", json={"name": cid, "id": cid}, headers=user).status_code == 201
    for row in payload["diary"]:
        assert put_day(client, user, pamp7.pd.Timestamp(row["date"]).date(), row["migraine"], row["triggers"]).status_code == 200
    as_of = payload["as_of_date"]
    got = client.get(f"/v1/forecast?as_of={as_of}", headers=user)
    assert got.status_code == 200, got.text
    model = client.app.state.model.model
    expected = pamp7.forecast_ios(model, {**payload, "patient_id": user["X-User-Id"]})
    np.testing.assert_allclose([d["probability"] for d in got.json()["days"]],
                               [d["daily_migraine_probability"] for d in expected["forecast"]], atol=1e-12)
    assert got.json()["mode"] == expected["mode"]
