"""Database engine/session management.

Row-level security: every user-owned table has a Postgres RLS policy keyed on
the transaction-local setting ``app.user_id``. ``Session.info["user_id"]`` is
applied at the start of every transaction (``after_begin``), so even a bug in an
API query cannot read another user's rows. The application role must NOT own the
tables (or the tables must use FORCE ROW LEVEL SECURITY, which the migration sets).
"""

from __future__ import annotations

import uuid
from collections.abc import Iterator

from sqlalchemy import create_engine, event, text
from sqlalchemy.orm import DeclarativeBase, Session, sessionmaker

from app.config import get_settings


class Base(DeclarativeBase):
    pass


_engine = None
_SessionLocal: sessionmaker[Session] | None = None


def get_engine():
    global _engine, _SessionLocal
    if _engine is None:
        settings = get_settings()
        _engine = create_engine(settings.database_url, pool_pre_ping=True, future=True)
        _SessionLocal = sessionmaker(bind=_engine, autoflush=False, expire_on_commit=False)
    return _engine


def reset_engine() -> None:
    """Used by tests after changing DATABASE_URL."""
    global _engine, _SessionLocal
    if _engine is not None:
        _engine.dispose()
    _engine = None
    _SessionLocal = None


def session_factory() -> sessionmaker[Session]:
    get_engine()
    assert _SessionLocal is not None
    return _SessionLocal


@event.listens_for(Session, "after_begin")
def _apply_rls_context(session: Session, transaction, connection) -> None:  # noqa: ARG001
    user_id = session.info.get("user_id")
    connection.execute(
        text("SELECT set_config('app.user_id', :uid, true)"),
        {"uid": str(user_id) if user_id else ""},
    )


def set_session_user(session: Session, user_id: uuid.UUID | None) -> None:
    """Bind the RLS user for this session (applies immediately and on later transactions)."""
    session.info["user_id"] = user_id
    if session.in_transaction():
        session.execute(
            text("SELECT set_config('app.user_id', :uid, true)"),
            {"uid": str(user_id) if user_id else ""},
        )


def get_db() -> Iterator[Session]:
    db = session_factory()()
    try:
        yield db
    finally:
        db.close()


def role_bypasses_rls(engine=None) -> bool:
    """True if the connected role is superuser or BYPASSRLS — row-level security would not apply."""
    from sqlalchemy import text

    with (engine or get_engine()).connect() as c:
        row = c.execute(text("SELECT rolsuper OR rolbypassrls FROM pg_roles WHERE rolname = current_user")).first()
    return bool(row and row[0])
