"""Seeds the demo account used by the iOS "Use demo account" button.

Synthetic data only (not a real patient): 120 days, all 18 standard triggers,
a built-in `dehydration` custom trigger, ~10 % of days left unlogged, and
episodes on migraine days. Re-running replaces the demo account.

Effects are lagged, as in the model: yesterday's (3-day mean) short sleep,
high stress and dehydration raise today's risk. Trigger rates are close to the
training cohort (stress ~13 %, poor sleep ~10 %). The numeric effects are strong
on purpose so the v16 sleep/stress personalisation activates in the demo.

    python -m scripts.seed_demo
"""
import uuid
from datetime import date, datetime, time, timedelta, timezone

import numpy as np
from sqlalchemy.orm import sessionmaker

from app.config import settings
from app.db.models import CustomTrigger, DiaryEntry, Episode, User
from app.db.session import Base, make_engine
from app.ml.pamp7_v15_2_optimized import TRIGGERS

DEMO_USER_ID = "00000000-0000-4000-8000-000000000001"
DAYS = 120
# Rates of the chip-only triggers; sleep, stress, caffeine, exercise and smoking come from the raw inputs.
RATES = {t: 0.05 for t in TRIGGERS} | {"fatigue": 0.15, "weather_change": 0.12, "hormonal_change": 0.1,
                                       "emotional_change": 0.08, "noise": 0.08}


def seed(db_url: str = settings.db_url, today: date | None = None) -> None:
    engine = make_engine(db_url)
    Base.metadata.create_all(engine)
    rng = np.random.default_rng(7)
    today = today or date.today()
    with sessionmaker(bind=engine)() as db:
        old = db.get(User, DEMO_USER_ID)
        if old:
            db.delete(old)
            db.commit()
        user = User(id=DEMO_USER_ID, display_name="Maya Lin", timezone="Europe/Kyiv", lat_round=50.4, lon_round=30.5,
                    profile={"date_of_birth": "1994-04-15", "sex": "Female", "height_cm": 168, "weight_kg": 64,
                             "migraine_frequency": "3-4 per month"})
        db.add(user)
        db.flush()  # parent row first (no ORM relationships declared)
        db.add(CustomTrigger(user_id=user.id, id="dehydration", name="Dehydration", category="lifestyle", icon="drop", seq=1))
        seq = 2
        now = datetime.now(timezone.utc) - timedelta(minutes=5)
        sleep = np.round(np.clip(7.3 + rng.normal(0, 1.0, DAYS), 4, 11) * 2) / 2
        mood = np.zeros(DAYS)
        for i in range(1, DAYS):
            mood[i] = 0.6 * mood[i - 1] + rng.normal(0, 0.9)  # stress persists for a few days
        stress = np.clip(np.round(1.3 + mood), 0, 4).astype(int)
        water = rng.integers(2, 9, DAYS)
        weather = rng.random(DAYS) < RATES["weather_change"]
        short3 = np.convolve(7.3 - sleep, np.ones(3) / 3)[:DAYS]   # 3-day means ending each day
        stress3 = np.convolve(stress - 1.3, np.ones(3) / 3)[:DAYS]
        for i in range(DAYS):
            day = today - timedelta(days=DAYS - 1 - i)
            # Yesterday's inputs drive today's risk (same-day weather too).
            lag = i - 1 if i else 0
            logit = -2.9 + 1.2 * short3[lag] + 1.2 * stress3[lag] + 0.7 * (water[lag] < 4) + 0.6 * weather[i]
            migraine = int(rng.random() < 1 / (1 + np.exp(-logit)))
            if i < DAYS - 3 and rng.random() < 0.10:
                continue  # unlogged day: stays unknown, never zero
            caffeine = int(rng.choice([0, 1, 1, 2, 2, 3], p=[.2, .2, .2, .15, .15, .1]))
            activity = str(rng.choice(["light", "moderate", "intense"], p=[.5, .4, .1]))
            trig = {t: int(rng.random() < r) for t, r in RATES.items()}
            trig |= {"sleep_deprivation": int(sleep[i] < 6), "oversleep": int(sleep[i] > 9), "stress": int(stress[i] >= 3),
                     "caffeine": int(caffeine > 2), "weather_change": int(weather[i]), "dehydration": int(water[i] < 4)}
            if activity == "moderate":
                trig.pop("exercise")  # moderate activity says nothing about exercise -> unknown
            else:
                trig["exercise"] = int(activity == "intense")
            raw = {"sleep_hours": float(sleep[i]), "stress_level": int(stress[i]), "water_cups": int(water[i]),
                   "caffeine_cups": caffeine, "activity": activity, "nicotine": bool(trig["smoking"])}
            sources = {t: "derived" for t in ("sleep_deprivation", "oversleep", "stress", "caffeine", "exercise", "smoking", "dehydration")
                       if t in trig}
            sources |= {"weather_change": "auto_confirmed"}
            stamp = min(datetime.combine(day, time(21, 0), tzinfo=timezone.utc), now)  # never in the future (LWW)
            db.add(DiaryEntry(user_id=user.id, date=day, migraine=migraine, triggers=trig, sources=sources, raw=raw,
                              client_updated_at=stamp, server_updated_at=stamp, seq=seq))
            seq += 1
            if migraine:
                start = datetime.combine(day, time(int(rng.integers(6, 16)), 0), tzinfo=timezone.utc)
                start = max(min(start, now - timedelta(hours=1)), datetime.combine(day, time(0, 5), tzinfo=timezone.utc))
                end = min(start + timedelta(hours=int(rng.integers(4, 14))), now)
                db.add(Episode(user_id=user.id, id=str(uuid.uuid4()), started_at=start,
                               ended_at=end, pain=int(rng.integers(4, 10)),
                               symptoms=["Nausea", "Light Sensitivity"], location="Left temple", relief="resolved",
                               meds=[{"name": "Sumatriptan", "dosage": "50mg", "taken_at": (start + timedelta(hours=1)).isoformat(),
                                      "is_preventative": False}],
                               client_updated_at=stamp, server_updated_at=stamp, seq=seq))
                seq += 1
        user.change_seq = seq
        db.commit()
        print(f"Seeded demo user {DEMO_USER_ID} with {DAYS} days ending {today}")


if __name__ == "__main__":
    seed()
