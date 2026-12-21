from __future__ import annotations

import uuid

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.domain import CONSENT_PURPOSES, CURRENT_CONSENT_VERSION
from app.errors import AppError
from app.models import Consent
from app.services import audit


def current(db: Session, user_id: uuid.UUID) -> dict[str, bool]:
    rows = db.scalars(select(Consent).where(Consent.user_id == user_id).order_by(Consent.created_at)).all()
    state = {p: False for p in CONSENT_PURPOSES}
    for r in rows:
        state[r.purpose] = r.granted
    return state


def set_consent(db: Session, user_id: uuid.UUID, purpose: str, granted: bool) -> Consent:
    c = Consent(user_id=user_id, purpose=purpose, version=CURRENT_CONSENT_VERSION, granted=granted)
    db.add(c)
    audit.record(db, user_id, "consent_changed", purpose=purpose, granted=granted, version=CURRENT_CONSENT_VERSION)
    db.flush()
    return c


def latest(db: Session, user_id: uuid.UUID, purpose: str) -> Consent | None:
    return db.scalars(
        select(Consent).where(Consent.user_id == user_id, Consent.purpose == purpose).order_by(Consent.created_at.desc()).limit(1)
    ).first()


def require(db: Session, user_id: uuid.UUID, purpose: str) -> Consent:
    c = latest(db, user_id, purpose)
    if c is None or not c.granted:
        raise AppError(403, "consent_required", f"Precisamos do seu consentimento para: {CONSENT_PURPOSES[purpose]}.",
                       {"purpose": purpose})
    return c
