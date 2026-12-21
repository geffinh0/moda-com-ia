"""Single place that builds providers from settings. Tests replace attributes here."""

from __future__ import annotations

from dataclasses import dataclass

from app.config import Settings
from app.providers.language import StylistLanguageProvider, build_language_provider
from app.providers.storage import LocalStorage, build_storage
from app.providers.vision import BackgroundRemovalProvider, GarmentVisionProvider, build_background, build_vision
from app.providers.weather import WeatherService, build_weather


@dataclass
class Providers:
    language: StylistLanguageProvider
    storage: LocalStorage
    vision: GarmentVisionProvider | None
    background: BackgroundRemovalProvider
    weather: WeatherService


def build_providers(settings: Settings) -> Providers:
    return Providers(
        language=build_language_provider(settings),
        storage=build_storage(settings),
        vision=build_vision(settings),
        background=build_background(settings),
        weather=build_weather(settings),
    )
