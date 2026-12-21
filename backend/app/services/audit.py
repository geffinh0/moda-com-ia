from __future__ import annotations

import uuid

from sqlalchemy.orm import Session

from app.models import AuditEvent


def record(db: Session, user_id: uuid.UUID | None, event_type: str, **details) -> None:
    """Privacy/account events only. `details` must never hold sensitive values."""
    db.add(AuditEvent(user_id=user_id, event_type=event_type, details=details))
