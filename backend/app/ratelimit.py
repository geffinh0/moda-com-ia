"""Small in-process sliding-window rate limiter. One instance only: with several API
replicas, move this to a shared store (Redis) — documented in docs/DEPLOYMENT.md."""

from __future__ import annotations

import threading
import time
from collections import defaultdict, deque

from app.errors import AppError


class RateLimiter:
    def __init__(self) -> None:
        self._hits: dict[str, deque] = defaultdict(deque)
        self._lock = threading.Lock()

    def check(self, key: str, limit: int, window_seconds: int = 60) -> None:
        now = time.monotonic()
        with self._lock:
            q = self._hits[key]
            while q and now - q[0] > window_seconds:
                q.popleft()
            if len(q) >= limit:
                retry = int(window_seconds - (now - q[0])) + 1
                raise AppError(429, "rate_limited", f"Muitas tentativas. Tente de novo em {retry} s.", {"retry_after": retry})
            q.append(now)

    def reset(self) -> None:
        with self._lock:
            self._hits.clear()


limiter = RateLimiter()
