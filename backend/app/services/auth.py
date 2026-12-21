"""Registration, login and refresh-token rotation with reuse detection.

A refresh token is single-use. Presenting an already-rotated token revokes the whole
token family (likely theft), forcing a new login on every device of that family."""

from __future__ import annotations

import uuid
from datetime import UTC, datetime, timedelta

from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.config import get_settings
from app.errors import AppError
from app.models import RefreshToken, StyleProfile, User
from app.security import create_access_token, dummy_verify, hash_password, hash_token, new_refresh_token, verify_password
from app.services import audit, consent
from app.db import set_session_user


def _issue(db: Session, user_id: uuid.UUID, family: uuid.UUID | None = None) -> dict:
    s = get_settings()
    raw = new_refresh_token()
    db.add(RefreshToken(user_id=user_id, token_hash=hash_token(raw), family_id=family or uuid.uuid4(),
                        expires_at=datetime.now(UTC) + timedelta(days=s.refresh_token_days)))
    access, expires = create_access_token(user_id)
    return {"access_token": access, "refresh_token": raw, "token_type": "bearer", "expires_in": expires}


def register(db: Session, email: str, password: str, display_name: str | None) -> dict:
    email = email.strip().lower()
    if db.scalar(select(User.id).where(User.email == email)):
        raise AppError(409, "email_taken", "Já existe uma conta com este e-mail.")
    user = User(email=email, password_hash=hash_password(password), display_name=display_name)
    db.add(user)
    try:
        db.flush()
    except IntegrityError as exc:
        db.rollback()
        raise AppError(409, "email_taken", "Já existe uma conta com este e-mail.") from exc
    set_session_user(db, user.id)
    db.add(StyleProfile(user_id=user.id))
    consent.set_consent(db, user.id, "terms", True)
    consent.set_consent(db, user.id, "privacy_policy", True)
    audit.record(db, user.id, "account_created")
    tokens = _issue(db, user.id)
    db.commit()
    return tokens


def login(db: Session, email: str, password: str) -> dict:
    user = db.scalar(select(User).where(User.email == email.strip().lower()))
    if user is None:
        dummy_verify()
        raise AppError(401, "invalid_credentials", "E-mail ou senha incorretos.")
    if not verify_password(user.password_hash, password):
        raise AppError(401, "invalid_credentials", "E-mail ou senha incorretos.")
    tokens = _issue(db, user.id)
    db.commit()
    return tokens


def refresh(db: Session, raw: str) -> dict:
    token = db.scalar(select(RefreshToken).where(RefreshToken.token_hash == hash_token(raw)))
    now = datetime.now(UTC)
    if token is None:
        raise AppError(401, "invalid_refresh", "Sessão inválida. Faça login novamente.")
    if token.revoked_at is not None:
        db.execute(update(RefreshToken).where(RefreshToken.family_id == token.family_id, RefreshToken.revoked_at.is_(None))
                   .values(revoked_at=now))
        audit.record(db, token.user_id, "refresh_token_reuse_detected")
        db.commit()
        raise AppError(401, "invalid_refresh", "Sessão encerrada por segurança. Faça login novamente.")
    if token.expires_at < now:
        raise AppError(401, "invalid_refresh", "Sessão expirada. Faça login novamente.")
    token.revoked_at = now
    tokens = _issue(db, token.user_id, token.family_id)
    db.commit()
    return tokens


def logout(db: Session, raw: str) -> None:
    token = db.scalar(select(RefreshToken).where(RefreshToken.token_hash == hash_token(raw)))
    if token and token.revoked_at is None:
        db.execute(update(RefreshToken).where(RefreshToken.family_id == token.family_id).values(revoked_at=datetime.now(UTC)))
        db.commit()
