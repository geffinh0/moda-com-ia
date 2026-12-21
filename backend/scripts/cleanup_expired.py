"""Delete expired temporary uploads (unconfirmed garment photos). Run hourly (cron/systemd timer)."""

from __future__ import annotations

from datetime import UTC, datetime

from sqlalchemy import select

from app.config import get_settings
from app.db import session_factory, set_session_user
from app.models import MediaObject, User
from app.providers.storage import build_storage


def main() -> int:
    storage = build_storage(get_settings())
    db = session_factory()()
    removed = 0
    for uid in db.scalars(select(User.id)).all():  # RLS: process user by user
        set_session_user(db, uid)
        expired = db.scalars(select(MediaObject).where(MediaObject.expires_at.is_not(None),
                                                       MediaObject.expires_at < datetime.now(UTC))).all()
        for m in expired:
            storage.delete(m.storage_key)
            db.delete(m)
            removed += 1
        db.commit()
    print(f"uploads expirados removidos: {removed}")
    return removed


if __name__ == "__main__":
    main()
