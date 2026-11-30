"""Aura backend entry point: `uvicorn app.main:app`."""
import logging
import time
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from sqlalchemy.orm import sessionmaker

from app import errors
from app.api.v1 import diary, forecast, health, users
from app.config import settings
from app.db.session import Base, make_engine
from app.ml.loader import ModelLoadError, load_model

log = logging.getLogger("aura")


def create_app(db_url: str | None = None, load_ml: bool = True) -> FastAPI:
    engine = make_engine(db_url or settings.db_url)

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        Base.metadata.create_all(engine)
        app.state.model = None
        if load_ml:
            try:
                app.state.model = load_model(settings.model_dir, settings.model_sha256)
                log.info("PAMP-7 loaded (%s)", app.state.model.sha256[:12])
            except ModelLoadError as exc:  # serve 503 on forecast routes instead of crashing
                log.error("Model not loaded: %s", exc)
        yield

    app = FastAPI(title="Aura API", version="1.0", lifespan=lifespan,
                  description="Research prototype. PAMP-7 forecasts are not clinically validated.")
    app.state.session_factory = sessionmaker(bind=engine, expire_on_commit=False)
    errors.install(app)

    @app.middleware("http")
    async def access_log(request: Request, call_next):
        # Privacy: route, status and timing only — never bodies, diaries or forecasts.
        start = time.perf_counter()
        response = await call_next(request)
        user = (request.headers.get("x-user-id") or "-")[:8]
        log.info("%s %s %s %.1fms user=%s", request.method, request.url.path, response.status_code,
                 (time.perf_counter() - start) * 1000, user)
        return response

    app.include_router(health.router)
    for module in (users, diary, forecast):
        app.include_router(module.router, prefix="/v1")
    return app


logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
app = create_app()
