"""WeatherProvider adapters (MET Norway default, Open-Meteo optional).

Privacy: coordinates are rounded to 0.1° (~11 km) before leaving the backend. Every
reading keeps provider, location granularity, forecast time and retrieval time. When no
provider works, callers receive ``None`` and must say the look is not weather-adjusted.
"""

from __future__ import annotations

import json
import threading
import time
from dataclasses import asdict, dataclass
from datetime import UTC, datetime
from pathlib import Path
from typing import Protocol

import httpx

from app.config import Settings

_CITIES = json.loads((Path(__file__).resolve().parent.parent / "data" / "br_cities.json").read_text("utf-8"))["cities"]
CITIES_BY_CODE = {c["code"]: c for c in _CITIES}


def list_cities() -> list[dict]:
    return sorted(_CITIES, key=lambda c: c["name"])


CONDITION_LABELS = {
    "limpo": "Céu limpo",
    "parcialmente_nublado": "Parcialmente nublado",
    "nublado": "Nublado",
    "chuva_fraca": "Chuva fraca",
    "chuva": "Chuva",
    "tempestade": "Tempestade",
    "neblina": "Neblina",
    "neve": "Neve",
    "desconhecido": "Condição indisponível",
}


@dataclass
class WeatherReading:
    provider: str
    attribution: str
    location_label: str
    location_granularity: str  # "cidade" | "coordenada_0.1"
    latitude: float
    longitude: float
    forecast_time: str
    retrieved_at: str
    temperature_c: float
    min_c: float | None
    max_c: float | None
    apparent_c: float | None
    precipitation_mm_next_hours: float | None
    precipitation_probability: int | None
    condition: str
    condition_label: str

    def to_dict(self) -> dict:
        return asdict(self)


class WeatherProviderError(Exception):
    pass


class WeatherProvider(Protocol):
    name: str
    min_cache_seconds: int

    def fetch(self, lat: float, lon: float, label: str, granularity: str) -> WeatherReading: ...


def _met_condition(symbol: str | None) -> str:
    if not symbol:
        return "desconhecido"
    s = symbol.split("_")[0]
    if "thunder" in s:
        return "tempestade"
    if "snow" in s or "sleet" in s:
        return "neve"
    if s.startswith("light") and "rain" in s:
        return "chuva_fraca"
    if "rain" in s:
        return "chuva"
    if s == "fog":
        return "neblina"
    if s in ("clearsky", "fair"):
        return "limpo" if s == "clearsky" else "parcialmente_nublado"
    if s == "partlycloudy":
        return "parcialmente_nublado"
    if s == "cloudy":
        return "nublado"
    return "desconhecido"


def _wmo_condition(code: int | None) -> str:
    if code is None:
        return "desconhecido"
    if code == 0:
        return "limpo"
    if code in (1, 2):
        return "parcialmente_nublado"
    if code == 3:
        return "nublado"
    if code in (45, 48):
        return "neblina"
    if code in (51, 53, 55, 56, 57, 61, 80):
        return "chuva_fraca"
    if code in (63, 65, 66, 67, 81, 82):
        return "chuva"
    if code in (71, 73, 75, 77, 85, 86):
        return "neve"
    if code in (95, 96, 99):
        return "tempestade"
    return "desconhecido"


class MetNorwayWeather:
    """https://api.met.no/weatherapi/locationforecast/2.0 — free incl. commercial use, CC BY 4.0.
    Terms require an identifying User-Agent and caching (>= 3 h outside the Nordic region)."""

    name = "met_norway"
    min_cache_seconds = 3 * 3600
    attribution = "Dados meteorológicos: MET Norway (CC BY 4.0)"

    def __init__(self, user_agent: str, timeout: float, transport: httpx.BaseTransport | None = None):
        self._client = httpx.Client(
            base_url="https://api.met.no", headers={"User-Agent": user_agent}, timeout=timeout, transport=transport
        )

    def fetch(self, lat, lon, label, granularity):
        try:
            r = self._client.get("/weatherapi/locationforecast/2.0/compact", params={"lat": lat, "lon": lon})
        except httpx.HTTPError as exc:
            raise WeatherProviderError(f"MET Norway indisponível: {type(exc).__name__}") from exc
        if r.status_code != 200:
            raise WeatherProviderError(f"MET Norway respondeu HTTP {r.status_code}")
        try:
            series = r.json()["properties"]["timeseries"]
            first = series[0]
            details = first["data"]["instant"]["details"]
            temps = [s["data"]["instant"]["details"]["air_temperature"] for s in series[:13]]
            nxt = first["data"].get("next_6_hours") or first["data"].get("next_1_hours") or {}
            symbol = (first["data"].get("next_1_hours") or nxt).get("summary", {}).get("symbol_code")
            precip = (nxt.get("details") or {}).get("precipitation_amount")
            cond = _met_condition(symbol)
            return WeatherReading(
                provider=self.name, attribution=self.attribution, location_label=label,
                location_granularity=granularity, latitude=lat, longitude=lon,
                forecast_time=first["time"], retrieved_at=datetime.now(UTC).isoformat(),
                temperature_c=float(details["air_temperature"]), min_c=min(temps), max_c=max(temps),
                apparent_c=None, precipitation_mm_next_hours=precip, precipitation_probability=None,
                condition=cond, condition_label=CONDITION_LABELS[cond],
            )
        except (KeyError, IndexError, TypeError, ValueError) as exc:
            raise WeatherProviderError("Resposta inesperada do MET Norway") from exc


class OpenMeteoWeather:
    """https://api.open-meteo.com — free tier is NON-commercial; commercial use needs a paid
    plan (customer API key + customer-api host). Kept for that case."""

    name = "open_meteo"
    min_cache_seconds = 30 * 60
    attribution = "Dados meteorológicos: Open-Meteo.com (CC BY 4.0)"

    def __init__(self, timeout: float, base_url: str = "https://api.open-meteo.com", api_key: str = "",
                 transport: httpx.BaseTransport | None = None):
        self._client = httpx.Client(base_url=base_url, timeout=timeout, transport=transport)
        self._api_key = api_key

    def fetch(self, lat, lon, label, granularity):
        params = {
            "latitude": lat, "longitude": lon, "timezone": "auto", "forecast_days": 1,
            "current": "temperature_2m,apparent_temperature,weather_code,precipitation",
            "daily": "temperature_2m_max,temperature_2m_min,precipitation_probability_max",
        }
        if self._api_key:
            params["apikey"] = self._api_key
        try:
            r = self._client.get("/v1/forecast", params=params)
        except httpx.HTTPError as exc:
            raise WeatherProviderError(f"Open-Meteo indisponível: {type(exc).__name__}") from exc
        if r.status_code != 200:
            raise WeatherProviderError(f"Open-Meteo respondeu HTTP {r.status_code}")
        try:
            d = r.json()
            cur, daily = d["current"], d["daily"]
            cond = _wmo_condition(cur.get("weather_code"))
            prob = (daily.get("precipitation_probability_max") or [None])[0]
            return WeatherReading(
                provider=self.name, attribution=self.attribution, location_label=label,
                location_granularity=granularity, latitude=lat, longitude=lon,
                forecast_time=cur["time"], retrieved_at=datetime.now(UTC).isoformat(),
                temperature_c=float(cur["temperature_2m"]), min_c=daily["temperature_2m_min"][0],
                max_c=daily["temperature_2m_max"][0], apparent_c=cur.get("apparent_temperature"),
                precipitation_mm_next_hours=cur.get("precipitation"),
                precipitation_probability=int(prob) if prob is not None else None,
                condition=cond, condition_label=CONDITION_LABELS[cond],
            )
        except (KeyError, IndexError, TypeError, ValueError) as exc:
            raise WeatherProviderError("Resposta inesperada do Open-Meteo") from exc


class WeatherService:
    """Caching facade. Thread-safe in-process TTL cache (one entry per rounded coordinate)."""

    def __init__(self, provider: WeatherProvider | None, cache_minutes: int):
        self.provider = provider
        self.ttl = max(cache_minutes * 60, provider.min_cache_seconds if provider else 0)
        self._cache: dict[tuple, tuple[float, WeatherReading]] = {}
        self._lock = threading.Lock()

    @property
    def enabled(self) -> bool:
        return self.provider is not None

    def for_city(self, code: str) -> WeatherReading | None:
        city = CITIES_BY_CODE.get(code)
        if not city:
            raise WeatherProviderError("Cidade desconhecida")
        return self._get(city["lat"], city["lon"], f'{city["name"]} - {city["uf"]}', "cidade")

    def for_coordinates(self, lat: float, lon: float) -> WeatherReading | None:
        return self._get(lat, lon, "Sua região (aprox. 11 km)", "coordenada_0.1")

    def _get(self, lat: float, lon: float, label: str, granularity: str) -> WeatherReading | None:
        if not self.provider:
            return None
        lat, lon = round(lat, 1), round(lon, 1)
        key = (self.provider.name, lat, lon)
        now = time.time()
        with self._lock:
            hit = self._cache.get(key)
            if hit and now - hit[0] < self.ttl:
                reading = hit[1]
                reading.location_label = label
                return reading
        reading = self.provider.fetch(lat, lon, label, granularity)
        with self._lock:
            self._cache[key] = (now, reading)
        return reading


def build_weather(settings: Settings) -> WeatherService:
    provider: WeatherProvider | None = None
    if settings.weather_provider == "met_norway":
        provider = MetNorwayWeather(settings.weather_user_agent, settings.weather_timeout_seconds)
    elif settings.weather_provider == "open_meteo":
        provider = OpenMeteoWeather(settings.weather_timeout_seconds)
    return WeatherService(provider, settings.weather_cache_minutes)
