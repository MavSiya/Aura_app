# Aura backend (PAMP-7 v15.2 forecast service)

FastAPI service that stores the diary (server is the source of truth) and serves
7-day migraine forecasts from the unchanged PAMP-7 v15.2 model. Design: `../SERVER_DESIGN.md`.

## Quick start

```bash
make install        # Python 3.14.3 venv + pinned deps
make seed           # demo user "Maya Lin", id 00000000-0000-4000-8000-000000000001
make run            # http://localhost:8000/docs
make test           # golden + passport §7 acceptance + sync + weather
```

Try it:

```bash
curl -H 'X-User-Id: 00000000-0000-4000-8000-000000000001' localhost:8000/v1/forecast
```

For a real iPhone on the same Wi-Fi use `make lan` and set the base URL in the app's settings.

## Layout

| Path | What |
|---|---|
| `app/api/v1/` | Routers. Thin: parse → call service → return DTO |
| `app/services/` | Business rules: sync (LWW, tombstones), forecast + explanations, weather |
| `app/ml/` | `loader.py` (SHA-256 check, warm-up), `explain.py`, original model file (do not edit) |
| `app/db/` | SQLAlchemy tables, SQLite session (WAL) |
| `app/schemas/` | Pydantic request/response models (= OpenAPI) |
| `model/` | `pamp7_daily.joblib` + `summary.json` |
| `scripts/seed_demo.py` | Demo data |

## Config (env or `.env`)

`DB_URL`, `MODEL_DIR`, `MODEL_SHA256`, `BAND_LOW` (0.10), `BAND_HIGH` (0.25),
`WEATHER_PRESSURE_DELTA_HPA` (6), `WEATHER_TEMP_DELTA_C` (7), `MAX_DIARY_DAYS` (3650),
`MAX_CUSTOM_TRIGGERS` (50), `RATE_LIMIT_PER_MINUTE` (120).

## Rules that must not be broken

- Unknown values stay `null`, never `0`. The 7 probabilities are never summed.
- Explanations are direction/strength only, never a percentage.
- Run with **one worker** (the forecast cache is in-process).
- Mock auth (`X-User-Id`) is for local/LAN demos only.
- Load joblib only from this repo (verified by SHA-256). Never copy `park_verified.csv` here.
- Logs contain method, path, status, duration and a user-id prefix — no bodies.
- DB schema is created with `create_all`; delete `data/aura.db` after schema changes (Alembic later).
