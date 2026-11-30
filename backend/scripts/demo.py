"""End-to-end smoke check against a running server (``make run`` in another terminal).

Prints the demo user's 7-day forecast, then walks a fresh user through the
passport flow: population → log days → current mode → delete account.
"""

from __future__ import annotations

import os
import sys
from datetime import date, datetime, timedelta, timezone

import httpx

BASE = os.environ.get("AURA_URL", "http://localhost:8000")
DEMO_ID = "00000000-0000-4000-8000-000000000001"


def show(title: str, fc: dict) -> None:
    print(f"\n== {title}: mode={fc['mode']} last={fc['last_observed_date']}")
    for d in fc["days"]:
        print(f"   {d['date']}  {d['probability'] * 100:5.1f}%  {d['band']}")
    print(f"   peak: {fc['peak_day']}")
    for e in fc["explanations"]:
        print(f"   {e['direction']:>6} {e['strength']:<6} {e['trigger']}")


def main() -> int:
    with httpx.Client(base_url=BASE, timeout=10) as c:
        health = c.get("/health").json()
        print("health:", health)
        demo = {"X-User-Id": DEMO_ID}
        today = datetime.now(timezone.utc).date()
        r = c.get("/v1/forecast", headers=demo, params={"as_of": str(today)})
        if r.status_code == 401:
            print("demo user missing — run `make seed` first")
            return 1
        show("Maya Lin (seeded)", r.json())

        uid = c.post("/v1/users", json={"display_name": "Smoke", "timezone": "UTC"}).json()["user_id"]
        h = {"X-User-Id": uid}
        try:
            q = {"as_of": str(today)}
            show("new user, empty diary", c.get("/v1/forecast", headers=h, params=q).json())
            for i in range(7, -1, -1):
                d: date = today - timedelta(days=i)
                trig = {"stress": int(i % 2 == 0), "sleep_deprivation": int(i < 2)}
                c.put(f"/v1/diary/{d}", headers=h, json={
                    "migraine": int(i == 3), "triggers": trig,
                    "client_updated_at": datetime.now(timezone.utc).isoformat(),
                }).raise_for_status()
            show("after 8 logged days", c.get("/v1/forecast", headers=h, params=q).json())
            hist = c.get("/v1/forecast/history", headers=h, params={**q, "days": 7}).json()
            print(f"\nhistory points: {len(hist['points'])}")
        finally:
            c.delete("/v1/account", headers=h)
            print("smoke user deleted")
    return 0


if __name__ == "__main__":
    sys.exit(main())
