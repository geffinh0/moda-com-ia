"""Object storage behind an interface. ``LocalStorage`` keeps files on disk and serves them
through short-lived HMAC-signed URLs (``/media/{key}?exp=..&sig=..``). An S3-compatible
implementation only needs put/get/delete/signed_url (documented in docs/ARCHITECTURE.md)."""

from __future__ import annotations

import time
from pathlib import Path
from typing import Protocol
from urllib.parse import quote

from app.config import Settings
from app.security import sign, verify_signature


class StorageProvider(Protocol):
    def put(self, key: str, data: bytes, content_type: str) -> None: ...
    def get(self, key: str) -> bytes: ...
    def delete(self, key: str) -> None: ...
    def signed_url(self, key: str, seconds: int | None = None) -> str: ...


class LocalStorage:
    def __init__(self, root: Path, public_base_url: str, default_seconds: int):
        self.root = root.resolve()
        self.root.mkdir(parents=True, exist_ok=True)
        self.public_base_url = public_base_url.rstrip("/")
        self.default_seconds = default_seconds

    def _path(self, key: str) -> Path:
        p = (self.root / key).resolve()
        if not str(p).startswith(str(self.root) + "/"):
            raise ValueError("chave de armazenamento inválida")
        return p

    def put(self, key: str, data: bytes, content_type: str) -> None:  # noqa: ARG002
        p = self._path(key)
        p.parent.mkdir(parents=True, exist_ok=True)
        tmp = p.with_suffix(p.suffix + ".tmp")
        tmp.write_bytes(data)
        tmp.replace(p)

    def get(self, key: str) -> bytes:
        return self._path(key).read_bytes()

    def delete(self, key: str) -> None:
        p = self._path(key)
        p.unlink(missing_ok=True)

    def signed_url(self, key: str, seconds: int | None = None) -> str:
        exp = int(time.time()) + (seconds or self.default_seconds)
        sig = sign(f"{key}:{exp}")
        return f"{self.public_base_url}/media/{quote(key)}?exp={exp}&sig={sig}"

    @staticmethod
    def check_signature(key: str, exp: int, sig: str) -> bool:
        return exp >= int(time.time()) and verify_signature(f"{key}:{exp}", sig)


def build_storage(settings: Settings) -> LocalStorage:
    return LocalStorage(settings.storage_local_root, settings.public_base_url, settings.signed_url_seconds)
