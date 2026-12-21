"""Integration fixtures: a real PostgreSQL test database migrated with Alembic (RLS included).

Set TEST_DATABASE_URL to override. External providers are replaced only at the network
boundary (httpx MockTransport / fake language provider) — the app code under test is real.
"""

from __future__ import annotations

import io
import os

import pytest
from PIL import Image

TEST_DB = os.environ.get("TEST_DATABASE_URL", "postgresql+psycopg://stylist:stylist_dev@localhost:5432/stylist_test")
os.environ["DATABASE_URL"] = TEST_DB
os.environ["ENVIRONMENT"] = "test"
os.environ.setdefault("JWT_SECRET", "test-secret-test-secret-test-secret-123")
os.environ.setdefault("STORAGE_SIGNING_SECRET", "test-signing-secret")


@pytest.fixture(scope="session")
def migrated():
    from alembic import command
    from alembic.config import Config

    from app.config import get_settings

    get_settings.cache_clear()
    cfg = Config(os.path.join(os.path.dirname(__file__), "..", "alembic.ini"))
    cfg.set_main_option("script_location", os.path.join(os.path.dirname(__file__), "..", "migrations"))
    command.downgrade(cfg, "base")
    command.upgrade(cfg, "head")
    yield


@pytest.fixture
def app(migrated, tmp_path, monkeypatch):
    from sqlalchemy import text

    from app.config import get_settings
    from app.db import get_engine, reset_engine
    from app.models import Base
    from app.ratelimit import limiter

    monkeypatch.setenv("STORAGE_LOCAL_ROOT", str(tmp_path / "storage"))
    get_settings.cache_clear()
    reset_engine()
    with get_engine().begin() as c:
        tables = ", ".join(t.name for t in Base.metadata.sorted_tables)
        c.execute(text(f"TRUNCATE {tables} CASCADE"))
    limiter.reset()
    from app.main import create_app

    application = create_app()
    yield application
    get_settings.cache_clear()


@pytest.fixture
def client(app):
    from fastapi.testclient import TestClient

    with TestClient(app) as c:
        yield c


def register(client, email="ana@example.com", password="SenhaForte123", **extra):
    r = client.post("/api/v1/auth/register", json={"email": email, "password": password, "display_name": "Ana",
                                                   "accept_terms": True, "accept_privacy": True, **extra})
    assert r.status_code == 201, r.text
    return r.json()


def auth_headers(tokens) -> dict:
    return {"Authorization": f"Bearer {tokens['access_token']}"}


@pytest.fixture
def user(client):
    tokens = register(client)
    return {"tokens": tokens, "h": auth_headers(tokens)}


@pytest.fixture
def other_user(client):
    tokens = register(client, email="bia@example.com")
    return {"tokens": tokens, "h": auth_headers(tokens)}


def png_bytes(color=(31, 44, 76), size=(240, 300)) -> bytes:
    img = Image.new("RGB", size, (245, 245, 245))
    for x in range(60, 180):
        for y in range(50, 250):
            img.putpixel((x, y), color)
    buf = io.BytesIO()
    img.save(buf, "PNG")
    return buf.getvalue()


BASIC_WARDROBE = [
    {"name": "Camiseta branca", "category": "top", "subcategory": "camiseta", "dominant_colors": ["branco"], "formality": 1, "warmth": 1},
    {"name": "Camisa social azul-clara", "category": "top", "subcategory": "camisa", "dominant_colors": ["azul_claro"], "formality": 4, "warmth": 2},
    {"name": "Jeans escuro", "category": "bottom", "subcategory": "jeans", "dominant_colors": ["jeans"], "formality": 2, "warmth": 3},
    {"name": "Calça de alfaiataria preta", "category": "bottom", "subcategory": "calça", "dominant_colors": ["preto"], "formality": 4, "warmth": 3},
    {"name": "Blazer cinza", "category": "outerwear", "subcategory": "blazer", "dominant_colors": ["cinza"], "formality": 4, "warmth": 3},
    {"name": "Tênis branco", "category": "shoes", "subcategory": "tênis", "dominant_colors": ["branco"], "formality": 1, "warmth": 2},
    {"name": "Mocassim caramelo", "category": "shoes", "subcategory": "mocassim", "dominant_colors": ["caramelo"], "formality": 4, "warmth": 2},
]


def add_wardrobe(client, h, items=BASIC_WARDROBE) -> list[dict]:
    out = []
    for it in items:
        r = client.post("/api/v1/wardrobe", json=it, headers=h)
        assert r.status_code == 201, r.text
        out.append(r.json())
    return out
