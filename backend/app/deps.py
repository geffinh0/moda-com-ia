from __future__ import annotations

import uuid
from typing import Annotated

from fastapi import Depends, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app.db import get_db, set_session_user
from app.errors import AppError
from app.models import User
from app.providers.registry import Providers
from app.security import decode_access_token

_bearer = HTTPBearer(auto_error=False)

DB = Annotated[Session, Depends(get_db)]


def get_providers(request: Request) -> Providers:
    return request.app.state.providers


ProvidersDep = Annotated[Providers, Depends(get_providers)]


def get_current_user(
    request: Request, db: DB, creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)]
) -> User:
    if creds is None or creds.scheme.lower() != "bearer":
        raise AppError(401, "unauthorized", "Faça login para continuar.")
    user_id = decode_access_token(creds.credentials)
    if user_id is None:
        raise AppError(401, "unauthorized", "Sessão expirada. Faça login novamente.")
    user = db.get(User, user_id)
    if user is None:
        raise AppError(401, "unauthorized", "Conta não encontrada.")
    set_session_user(db, user.id)  # row-level security for everything this request touches
    request.state.user_id = str(user.id)
    return user


CurrentUser = Annotated[User, Depends(get_current_user)]


def parse_uuid(value: str, what: str = "Recurso") -> uuid.UUID:
    try:
        return uuid.UUID(value)
    except ValueError as exc:
        raise AppError(404, "not_found", f"{what} não encontrado(a).") from exc
