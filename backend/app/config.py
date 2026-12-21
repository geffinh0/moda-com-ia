"""Application settings, loaded from environment variables (see .env.example).

No secret has a usable default: in production the app refuses to start when
JWT_SECRET / STORAGE_SIGNING_SECRET are left at their development placeholders.
"""

from __future__ import annotations

from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import Field, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

_DEV_PLACEHOLDER = "dev-only-change-me-never-use-in-production"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    environment: Literal["development", "test", "production"] = "development"
    app_name: str = "Personal Stylist AI"
    api_prefix: str = "/api/v1"

    database_url: str = "postgresql+psycopg://stylist:stylist_dev@localhost:5432/stylist_dev"

    # Auth
    jwt_secret: str = _DEV_PLACEHOLDER
    jwt_algorithm: str = "HS256"
    access_token_minutes: int = 15
    refresh_token_days: int = 30

    # CORS (Flutter web dev server / production web origin)
    cors_origins: list[str] = Field(default_factory=lambda: ["http://localhost:8080"])

    # Storage
    storage_backend: Literal["local"] = "local"
    storage_local_root: Path = Path("var/storage")
    storage_signing_secret: str = _DEV_PLACEHOLDER
    signed_url_seconds: int = 300
    public_base_url: str = "http://localhost:8000"
    max_upload_bytes: int = 10 * 1024 * 1024
    temp_upload_retention_hours: int = 24

    # Language model (OpenAI-compatible: llama.cpp server, vLLM, Ollama /v1)
    llm_provider: Literal["openai_compatible", "none"] = "none"
    llm_base_url: str = ""
    llm_api_key: str = ""
    llm_model: str = "qwen2.5-1.5b-instruct"
    llm_timeout_seconds: float = 30.0
    llm_max_retries: int = 1

    # Weather
    weather_provider: Literal["open_meteo", "met_norway", "none"] = "none"
    weather_user_agent: str = "PersonalStylistAI/0.1 (contato: configure WEATHER_USER_AGENT)"
    weather_cache_minutes: int = 30
    weather_timeout_seconds: float = 8.0

    # Vision / background removal
    vision_provider: Literal["heuristic", "none"] = "heuristic"
    background_provider: Literal["none", "rembg"] = "none"

    # Rate limits (per process; use a shared store when running >1 instance)
    rate_limit_auth_per_minute: int = 10
    rate_limit_ai_per_minute: int = 20

    # Demo fixtures (fictitious size charts etc.) — never enable in production
    demo_mode: bool = False

    @model_validator(mode="after")
    def _production_guards(self) -> Settings:
        if self.environment == "production":
            if _DEV_PLACEHOLDER in (self.jwt_secret, self.storage_signing_secret):
                raise ValueError("JWT_SECRET e STORAGE_SIGNING_SECRET precisam ser definidos em produção.")
            if len(self.jwt_secret) < 32:
                raise ValueError("JWT_SECRET deve ter pelo menos 32 caracteres.")
            if self.demo_mode:
                raise ValueError("DEMO_MODE não pode ser usado em produção.")
        return self


@lru_cache
def get_settings() -> Settings:
    return Settings()
