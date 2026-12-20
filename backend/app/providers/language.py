"""StylistLanguageProvider: text generation behind a replaceable interface.

``OpenAICompatibleLanguageProvider`` talks to any server exposing
``/v1/chat/completions`` (llama.cpp server, vLLM, Ollama's /v1 layer). JSON output
is requested with ``response_format: json_schema`` (constrained decoding where the
runtime supports it) and is ALWAYS validated again with Pydantic here: a malformed or
off-schema answer raises ``LanguageProviderError`` so callers fall back to
deterministic text. The model endpoint and key live only in the backend.
"""

from __future__ import annotations

import json
import time
from dataclasses import dataclass, field
from typing import Protocol, TypeVar

import httpx
from pydantic import BaseModel, ValidationError

from app.config import Settings

T = TypeVar("T", bound=BaseModel)


class LanguageProviderError(Exception):
    """Provider unavailable, timed out, or returned something unusable."""


@dataclass
class ChatMessage:
    role: str  # system | user | assistant
    content: str


@dataclass
class GenerationResult:
    text: str
    provider: str
    model: str
    latency_ms: int
    usage: dict = field(default_factory=dict)


class StylistLanguageProvider(Protocol):
    name: str
    model: str

    def available(self) -> bool: ...

    def chat(self, messages: list[ChatMessage], *, max_tokens: int = 400, temperature: float = 0.4) -> GenerationResult: ...

    def structured(
        self, messages: list[ChatMessage], schema: type[T], *, max_tokens: int = 400, temperature: float = 0.2
    ) -> tuple[T, GenerationResult]: ...


class NullLanguageProvider:
    """Used when no model is configured. Never pretends to generate text."""

    name = "none"
    model = "none"

    def available(self) -> bool:
        return False

    def chat(self, messages, *, max_tokens=400, temperature=0.4):  # noqa: ARG002
        raise LanguageProviderError("Nenhum modelo de linguagem configurado.")

    def structured(self, messages, schema, *, max_tokens=400, temperature=0.2):  # noqa: ARG002
        raise LanguageProviderError("Nenhum modelo de linguagem configurado.")


def _strip_code_fences(text: str) -> str:
    t = text.strip()
    if t.startswith("```"):
        t = t.split("\n", 1)[1] if "\n" in t else ""
        if t.rstrip().endswith("```"):
            t = t.rstrip()[:-3]
    return t.strip()


class OpenAICompatibleLanguageProvider:
    name = "openai_compatible"

    def __init__(self, base_url: str, api_key: str, model: str, timeout: float = 30.0, max_retries: int = 1,
                 transport: httpx.BaseTransport | None = None):
        self.base_url = base_url.rstrip("/")
        self.model = model
        self.max_retries = max_retries
        headers = {"Authorization": f"Bearer {api_key}"} if api_key else {}
        self._client = httpx.Client(base_url=self.base_url, headers=headers, timeout=timeout, transport=transport)

    def available(self) -> bool:
        return bool(self.base_url)

    def _post(self, payload: dict) -> tuple[dict, int]:
        last_exc: Exception | None = None
        for attempt in range(self.max_retries + 1):
            start = time.perf_counter()
            try:
                resp = self._client.post("/v1/chat/completions", json=payload)
                latency = int((time.perf_counter() - start) * 1000)
                if resp.status_code >= 500 and attempt < self.max_retries:
                    last_exc = LanguageProviderError(f"HTTP {resp.status_code}")
                    time.sleep(0.5 * (attempt + 1))
                    continue
                if resp.status_code != 200:
                    raise LanguageProviderError(f"HTTP {resp.status_code} do provedor de linguagem")
                return resp.json(), latency
            except (httpx.TimeoutException, httpx.TransportError) as exc:
                last_exc = exc
                if attempt < self.max_retries:
                    time.sleep(0.5 * (attempt + 1))
                    continue
            except ValueError as exc:  # invalid JSON body
                raise LanguageProviderError("Resposta inválida do provedor de linguagem") from exc
        raise LanguageProviderError(f"Provedor de linguagem indisponível: {type(last_exc).__name__}")

    @staticmethod
    def _content(data: dict) -> str:
        try:
            content = data["choices"][0]["message"]["content"]
        except (KeyError, IndexError, TypeError) as exc:
            raise LanguageProviderError("Resposta sem conteúdo") from exc
        if not isinstance(content, str) or not content.strip():
            raise LanguageProviderError("Resposta vazia")
        return content

    def chat(self, messages, *, max_tokens=400, temperature=0.4):
        payload = {
            "model": self.model,
            "messages": [m.__dict__ for m in messages],
            "max_tokens": max_tokens,
            "temperature": temperature,
            "top_p": 0.8,
        }
        data, latency = self._post(payload)
        return GenerationResult(self._content(data).strip(), self.name, self.model, latency, data.get("usage") or {})

    def structured(self, messages, schema, *, max_tokens=400, temperature=0.2):
        json_schema = schema.model_json_schema()
        payload = {
            "model": self.model,
            "messages": [m.__dict__ for m in messages],
            "max_tokens": max_tokens,
            "temperature": temperature,
            "top_p": 0.8,
            "response_format": {
                "type": "json_schema",
                "json_schema": {"name": schema.__name__, "schema": json_schema, "strict": True},
            },
        }
        data, latency = self._post(payload)
        raw = _strip_code_fences(self._content(data))
        try:
            parsed = schema.model_validate(json.loads(raw))
        except (json.JSONDecodeError, ValidationError) as exc:
            raise LanguageProviderError("Saída do modelo fora do schema") from exc
        return parsed, GenerationResult(raw, self.name, self.model, latency, data.get("usage") or {})


def build_language_provider(settings: Settings) -> StylistLanguageProvider:
    if settings.llm_provider == "openai_compatible" and settings.llm_base_url:
        return OpenAICompatibleLanguageProvider(
            settings.llm_base_url,
            settings.llm_api_key,
            settings.llm_model,
            timeout=settings.llm_timeout_seconds,
            max_retries=settings.llm_max_retries,
        )
    return NullLanguageProvider()
