"""LGPD data-subject operations: export (art. 18 II/V), deletion (art. 18 VI) and photo removal."""

from __future__ import annotations

import hashlib
import uuid
from datetime import UTC, datetime

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import (
    AIInteraction,
    AuditEvent,
    BodyMeasurement,
    BrandSizeReference,
    ColorProfile,
    Consent,
    MediaObject,
    Outfit,
    OutfitFeedback,
    SizeRecommendation,
    StyleProfile,
    StylistConversation,
    User,
    WardrobeItem,
    WearEvent,
)
from app.providers.registry import Providers
from app.services import audit

_SKIP = {"password_hash"}


def _row(obj) -> dict:
    out = {}
    for col in obj.__table__.columns:
        if col.name in _SKIP:
            continue
        v = getattr(obj, col.name)
        out[col.name] = v.isoformat() if hasattr(v, "isoformat") else (str(v) if isinstance(v, uuid.UUID) else v)
        if isinstance(v, list):
            out[col.name] = [str(x) if isinstance(x, uuid.UUID) else x for x in v]
    return out


def export(db: Session, providers: Providers, user: User) -> dict:
    uid = user.id

    def rows(model):
        return [_row(r) for r in db.scalars(select(model).where(model.user_id == uid)).all()]

    media = db.scalars(select(MediaObject).where(MediaObject.user_id == uid)).all()
    conversations = []
    for conv in db.scalars(select(StylistConversation).where(StylistConversation.user_id == uid)).all():
        conversations.append({**_row(conv), "messages": [_row(m) for m in conv.messages]})
    outfits = []
    for o in db.scalars(select(Outfit).where(Outfit.user_id == uid)).unique().all():
        outfits.append({**_row(o), "items": [{"wardrobe_item_id": str(i.wardrobe_item_id), "role": i.role} for i in o.items]})
    audit.record(db, uid, "data_exported")
    db.commit()
    return {
        "exported_at": datetime.now(UTC).isoformat(),
        "format_version": 1,
        "account": _row(user),
        "style_profile": rows(StyleProfile),
        "body_measurements": rows(BodyMeasurement),
        "brand_size_references": rows(BrandSizeReference),
        "consents": rows(Consent),
        "wardrobe_items": rows(WardrobeItem),
        "wear_events": rows(WearEvent),
        "outfits": outfits,
        "outfit_feedback": rows(OutfitFeedback),
        "color_profiles": rows(ColorProfile),
        "size_recommendations": rows(SizeRecommendation),
        "stylist_conversations": conversations,
        "ai_interactions": rows(AIInteraction),
        "photos": [{**_row(m), "download_url": providers.storage.signed_url(m.storage_key, 3600)} for m in media],
        "audit_events": [_row(a) for a in db.scalars(select(AuditEvent).where(AuditEvent.user_id == uid)).all()],
        "notes": "Links de fotos expiram em 1 hora. Selfies da análise de cor nunca foram enviadas ao servidor.",
    }


def delete_account(db: Session, providers: Providers, user: User) -> dict:
    uid = user.id
    media = db.scalars(select(MediaObject).where(MediaObject.user_id == uid)).all()
    removed_files = 0
    for m in media:
        providers.storage.delete(m.storage_key)
        removed_files += 1
    subject = hashlib.sha256(str(uid).encode()).hexdigest()[:16]  # non-reversible reference for the audit trail
    db.delete(user)  # FK cascades remove every user-owned row; audit rows keep user_id = NULL
    db.flush()
    audit.record(db, None, "account_deleted", subject_ref=subject, files_removed=removed_files)
    db.commit()
    return {"deleted": True, "files_removed": removed_files}


def delete_photo(db: Session, providers: Providers, user: User, media_id: uuid.UUID) -> bool:
    m = db.get(MediaObject, media_id)
    if m is None or m.user_id != user.id:
        return False
    for item in db.scalars(select(WardrobeItem).where(
            (WardrobeItem.image_original_id == media_id) | (WardrobeItem.image_processed_id == media_id)
            | (WardrobeItem.image_thumb_id == media_id))).all():
        for attr in ("image_original_id", "image_processed_id", "image_thumb_id"):
            if getattr(item, attr) == media_id:
                setattr(item, attr, None)
        if not (item.image_original_id or item.image_thumb_id):
            item.image_processing_status = "none"
    db.flush()
    providers.storage.delete(m.storage_key)
    db.delete(m)
    audit.record(db, user.id, "photo_deleted", media_kind=m.kind)
    db.commit()
    return True
