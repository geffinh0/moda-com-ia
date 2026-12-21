from __future__ import annotations

from fastapi import APIRouter, Query
from sqlalchemy import select

from app.config import get_settings
from app.deps import DB, CurrentUser, ProvidersDep, parse_uuid
from app.errors import AppError, not_found
from app.models import StylistConversation
from app.ratelimit import limiter
from app.schemas import ChatIn, ChatMessageOut, ChatOut, ConversationOut
from app.services import outfits as outfit_svc
from app.services import stylist as svc

router = APIRouter(prefix="/stylist", tags=["stylist"])


@router.post("/chat", response_model=ChatOut)
def chat(body: ChatIn, user: CurrentUser, db: DB, p: ProvidersDep):
    limiter.check(f"ai:{user.id}", get_settings().rate_limit_ai_per_minute)
    conv, msg, outfits = svc.chat(db, p, user, body.message, body.conversation_id, body.location)
    return ChatOut(conversation_id=conv.id, reply=ChatMessageOut.model_validate(msg, from_attributes=True),
                   outfits=[outfit_svc.to_out(db, p, o) for o in outfits])


@router.get("/status")
def status(user: CurrentUser, p: ProvidersDep):  # noqa: ARG001
    lp = p.language
    return {"language_model": lp.model if lp.available() else None, "available": lp.available(),
            "intent_routing": "regras determinísticas", "looks": "motor determinístico sobre o seu guarda-roupa"}


@router.get("/conversations", response_model=list[ConversationOut])
def conversations(user: CurrentUser, db: DB, limit: int = Query(20, ge=1, le=100), offset: int = Query(0, ge=0)):
    return db.scalars(select(StylistConversation).where(StylistConversation.user_id == user.id)
                      .order_by(StylistConversation.updated_at.desc()).limit(limit).offset(offset)).all()


@router.get("/conversations/{conversation_id}")
def conversation(conversation_id: str, user: CurrentUser, db: DB, p: ProvidersDep):
    conv = db.get(StylistConversation, parse_uuid(conversation_id, "Conversa"))
    if conv is None or conv.user_id != user.id:
        raise not_found("Conversa")
    outfit_ids = {oid for m in conv.messages for oid in m.outfit_ids}
    outfits = {}
    for oid in outfit_ids:
        try:
            outfits[str(oid)] = outfit_svc.to_out(db, p, outfit_svc.get_outfit(db, user.id, oid)).model_dump(mode="json")
        except AppError:  # outfit may have been deleted together with its items
            continue
    return {"id": str(conv.id), "title": conv.title,
            "messages": [ChatMessageOut.model_validate(m, from_attributes=True).model_dump(mode="json") for m in conv.messages],
            "outfits": outfits}


@router.delete("/conversations/{conversation_id}", status_code=204)
def delete_conversation(conversation_id: str, user: CurrentUser, db: DB):
    conv = db.get(StylistConversation, parse_uuid(conversation_id, "Conversa"))
    if conv is None or conv.user_id != user.id:
        raise not_found("Conversa")
    db.delete(conv)
    db.commit()
