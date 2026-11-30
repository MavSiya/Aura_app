"""Loads the trusted PAMP-7 weights once per process.

The joblib pickle references the top-level module name `pamp7_v15_2_optimized`,
so we register our bundled copy under that name before unpickling.
"""
import hashlib
import sys
from dataclasses import dataclass
from pathlib import Path

import joblib

from app.ml import pamp7_v15_2_optimized as pamp7
from app.ml import pamp7_v16_numeric as v16

sys.modules.setdefault("pamp7_v15_2_optimized", pamp7)

MODEL_FILE = "pamp7_daily.joblib"


class ModelLoadError(RuntimeError):
    pass


@dataclass(frozen=True)
class LoadedModel:
    model: "pamp7.DailyModel"
    cache: "pamp7.ForecastCache"
    sha256: str
    version: str = v16.VERSION


def load_model(model_dir: Path, expected_sha256: str) -> LoadedModel:
    path = model_dir / MODEL_FILE
    if not path.exists():
        raise ModelLoadError(f"Model file not found: {path}")
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    if digest != expected_sha256:
        raise ModelLoadError("Model SHA-256 mismatch; refusing to load untrusted weights")
    model = joblib.load(path)  # trusted local file only — never load client-supplied files
    cache = pamp7.ForecastCache(model, max_entries=64)
    _warm_up(cache)
    return LoadedModel(model=model, cache=cache, sha256=digest)


def _warm_up(cache: "pamp7.ForecastCache") -> None:
    result = cache.forecast({"patient_id": "__warmup__", "as_of_date": "2026-01-01", "diary": []})
    probs = [d["daily_migraine_probability"] for d in result["forecast"]]
    if len(probs) != pamp7.H or not all(0 <= p <= 1 for p in probs):
        raise ModelLoadError("Warm-up forecast failed")
    cache.clear("__warmup__")
