"""FastAPI application entry point: `uvicorn app.main:app` (from backend/)."""

from __future__ import annotations

import logging
import time
import uuid
from urllib.parse import unquote

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse, Response
from sqlalchemy import text

from app import errors
from app.api.v1 import account, discover, outfits, stylist, wardrobe
from app.config import get_settings
from app.db import get_engine, role_bypasses_rls
from app.logging_setup import configure
from app.providers.registry import build_providers
from app.providers.storage import LocalStorage

log = logging.getLogger("http")


def create_app() -> FastAPI:
    settings = get_settings()
    configure()
    app = FastAPI(title=settings.app_name, version="0.1.0",
                  docs_url="/docs" if settings.environment != "production" else None, redoc_url=None)
    app.state.providers = build_providers(settings)
    if settings.environment == "production" and role_bypasses_rls():
        raise RuntimeError("O papel do banco ignora RLS (superusuário/BYPASSRLS). Use um papel dedicado sem esses atributos.")
    errors.install(app)
    app.add_middleware(CORSMiddleware, allow_origins=settings.cors_origins, allow_credentials=False,
                       allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"], allow_headers=["Authorization", "Content-Type"])

    @app.middleware("http")
    async def request_context(request: Request, call_next):
        rid = request.headers.get("x-request-id", "")[:64] or uuid.uuid4().hex[:16]
        start = time.perf_counter()
        try:
            response = await call_next(request)
        except Exception:
            log.exception("unhandled error", extra={"request_id": rid, "path": request.url.path})
            response = JSONResponse({"error": {"code": "internal_error", "message": "Erro inesperado. Tente novamente.",
                                               "details": {"request_id": rid}}}, status_code=500)
        response.headers["X-Request-ID"] = rid
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["Referrer-Policy"] = "no-referrer"
        response.headers["X-Frame-Options"] = "DENY"
        if request.url.path.startswith(settings.api_prefix):
            response.headers["Cache-Control"] = "no-store"
        log.info("request", extra={"request_id": rid, "method": request.method, "path": request.url.path,  # no query string
                                   "status": response.status_code, "duration_ms": int((time.perf_counter() - start) * 1000),
                                   "user": getattr(request.state, "user_id", None)})
        return response

    for r in (account.router, wardrobe.router, outfits.router, stylist.router, discover.router):
        app.include_router(r, prefix=settings.api_prefix)

    @app.get("/health", tags=["ops"])
    def health():
        db_ok, rls = True, None
        try:
            with get_engine().connect() as c:
                c.execute(text("SELECT 1"))
            rls = not role_bypasses_rls()
        except Exception:  # noqa: BLE001
            db_ok = False
        p = app.state.providers
        body = {"status": "ok" if db_ok else "degraded", "database": db_ok, "row_level_security_effective": rls,
                "language_model": p.language.available(), "weather": p.weather.enabled,
                "vision": p.vision is not None, "background_removal": p.background.name}
        return JSONResponse(body, status_code=200 if db_ok else 503)

    @app.get("/media/{key:path}", include_in_schema=False)
    def media(key: str, exp: int, sig: str):
        key = unquote(key)
        storage: LocalStorage = app.state.providers.storage
        if not storage.check_signature(key, exp, sig):
            return JSONResponse({"error": {"code": "forbidden", "message": "Link expirado ou inválido.", "details": None}}, status_code=403)
        try:
            data = storage.get(key)
        except (FileNotFoundError, ValueError):
            return JSONResponse({"error": {"code": "not_found", "message": "Arquivo não encontrado.", "details": None}}, status_code=404)
        ctype = "image/webp" if key.endswith(".webp") else "image/png" if key.endswith(".png") else "image/jpeg"
        return Response(data, media_type=ctype, headers={"Cache-Control": "private, max-age=300"})

    return app


app = create_app()
