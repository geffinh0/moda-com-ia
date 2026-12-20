"""Password hashing (Argon2id) and JWT access tokens. Refresh tokens are opaque random
strings stored hashed (SHA-256) with rotation and reuse detection (app/services/auth.py)."""

from __future__ import annotations

import hashlib
import hmac
import secrets
import uuid
from datetime import UTC, datetime, timedelta

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError

from app.config import get_settings

_hasher = PasswordHasher()  # argon2-cffi defaults follow RFC 9106 low-memory profile


def hash_password(password: str) -> str:
    return _hasher.hash(password)


def verify_password(password_hash: str, password: str) -> bool:
    try:
        return _hasher.verify(password_hash, password)
    except (VerificationError, InvalidHashError):
        return False


# Constant-time dummy verification to reduce user-enumeration timing differences.
_DUMMY_HASH = _hasher.hash("dummy-password-for-timing")


def dummy_verify() -> None:
    verify_password(_DUMMY_HASH, "not-the-password")


def create_access_token(user_id: uuid.UUID) -> tuple[str, int]:
    s = get_settings()
    now = datetime.now(UTC)
    exp = now + timedelta(minutes=s.access_token_minutes)
    token = jwt.encode(
        {"sub": str(user_id), "iat": now, "exp": exp, "typ": "access", "jti": secrets.token_hex(8)},
        s.jwt_secret,
        algorithm=s.jwt_algorithm,
    )
    return token, s.access_token_minutes * 60


def decode_access_token(token: str) -> uuid.UUID | None:
    s = get_settings()
    try:
        payload = jwt.decode(token, s.jwt_secret, algorithms=[s.jwt_algorithm], options={"require": ["exp", "sub"]})
    except jwt.PyJWTError:
        return None
    if payload.get("typ") != "access":
        return None
    try:
        return uuid.UUID(payload["sub"])
    except ValueError:
        return None


def new_refresh_token() -> str:
    return secrets.token_urlsafe(48)


def hash_token(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


def sign(value: str) -> str:
    key = get_settings().storage_signing_secret.encode()
    return hmac.new(key, value.encode(), hashlib.sha256).hexdigest()


def verify_signature(value: str, signature: str) -> bool:
    return hmac.compare_digest(sign(value), signature)
