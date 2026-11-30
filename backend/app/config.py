"""Runtime configuration. Every value can be overridden with an env var or backend/.env."""
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

BACKEND_DIR = Path(__file__).resolve().parent.parent


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=BACKEND_DIR / ".env", extra="ignore")

    db_url: str = f"sqlite:///{BACKEND_DIR / 'data' / 'aura.db'}"
    model_dir: Path = BACKEND_DIR / "model"
    model_sha256: str = "0c318b8d1be43a98c825050ed9976073ea17b6fb4284c1e0218a3972d601ab13"

    # UI risk bands (non-clinical): low < band_low <= moderate < band_high <= high
    band_low: float = 0.10
    band_high: float = 0.25
    # Personal bands: both thresholds scale by (usual rate / population prior) ** exponent
    # once the v16 activation rule holds (see app/services/bands.py, docs/PERSONAL_BANDS.md).
    personal_bands_enabled: bool = True
    band_personal_exponent: float = 0.5

    # Weather auto-detection rule (engineering choice, not a clinical threshold)
    weather_pressure_delta_hpa: float = 6.0
    weather_temp_delta_c: float = 7.0
    open_meteo_url: str = "https://api.open-meteo.com/v1/forecast"
    weather_timeout_s: float = 5.0

    # Request limits
    max_diary_days: int = 3650
    max_custom_triggers: int = 50
    rate_limit_per_minute: int = 120


settings = Settings()
