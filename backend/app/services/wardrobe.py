"""Wardrobe persistence and the garment image workflow.

Image workflow (docs/AI_PIPELINE.md#fotos):
1. analyze_image: validate -> strip metadata -> store as *temporary* media (expires in
   TEMP_UPLOAD_RETENTION_HOURS) -> optional background removal -> local heuristic analysis
   -> return editable suggestions. Nothing is added to the wardrobe yet.
2. create_item(upload_id=...): the user confirmed/edited the attributes; the temporary
   media is promoted to the garment and its expiry cleared.
3. Unconfirmed uploads are deleted by scripts/cleanup_expired.py.
Manual entry (no photo) never depends on any AI provider.
"""

from __future__ import annotations

import io
import logging
import time
import uuid
from datetime import UTC, date, datetime, timedelta

from sqlalchemy import any_, func, or_, select
from sqlalchemy.orm import Session

from app.config import get_settings
from app.errors import AppError, not_found
from app.models import AIInteraction, MediaObject, OutfitItem, WardrobeItem, WearEvent
from app.providers.registry import Providers
from app.schemas import ImageRefs, WardrobeItemCreate, WardrobeItemOut, WardrobeItemPatch
from app.services import images
from app.services.outfit_engine.engine import ItemView

log = logging.getLogger("wardrobe")


def _media_url(db: Session, providers: Providers, media_id: uuid.UUID | None) -> str | None:
    if not media_id:
        return None
    m = db.get(MediaObject, media_id)
    return providers.storage.signed_url(m.storage_key) if m else None


def to_out(db: Session, providers: Providers, item: WardrobeItem) -> WardrobeItemOut:
    out = WardrobeItemOut.model_validate(item, from_attributes=True)
    out.images = ImageRefs(
        thumb_url=_media_url(db, providers, item.image_thumb_id),
        image_url=_media_url(db, providers, item.image_processed_id or item.image_original_id),
        processed=item.image_processed_id is not None,
    )
    return out


def to_view(item: WardrobeItem, today: date) -> ItemView:
    return ItemView(
        id=item.id, name=item.name, category=item.category, subcategory=item.subcategory,
        colors=list(item.dominant_colors or []), pattern=item.pattern, formality=item.formality, warmth=item.warmth,
        fit=item.fit, style_tags=list(item.style_tags or []), is_favorite=item.is_favorite, wear_count=item.wear_count,
        last_worn_at=item.last_worn_at, laundry_status=item.laundry_status, archived=item.archived_at is not None,
        age_days=max(0, (today - item.created_at.date()).days) if item.created_at else 30,
    )


def get_item(db: Session, user_id: uuid.UUID, item_id: uuid.UUID) -> WardrobeItem:
    item = db.get(WardrobeItem, item_id)
    if item is None or item.user_id != user_id:  # RLS already hides other users' rows; double check anyway
        raise not_found("Peça")
    return item


def list_items(db: Session, user_id: uuid.UUID, *, q: str | None, category: str | None, color: str | None,
               laundry: str | None, favorite: bool | None, archived: bool, not_worn_days: int | None,
               sort: str, limit: int, offset: int) -> tuple[list[WardrobeItem], int, dict[str, int]]:
    base = select(WardrobeItem).where(WardrobeItem.user_id == user_id)
    base = base.where(WardrobeItem.archived_at.is_not(None) if archived else WardrobeItem.archived_at.is_(None))
    counts = dict(db.execute(select(WardrobeItem.category, func.count()).where(
        WardrobeItem.user_id == user_id, WardrobeItem.archived_at.is_(None)).group_by(WardrobeItem.category)).all())
    if q:
        like = f"%{q.strip()[:60]}%"
        base = base.where(or_(WardrobeItem.name.ilike(like), WardrobeItem.subcategory.ilike(like),
                              WardrobeItem.brand.ilike(like), WardrobeItem.notes.ilike(like)))
    if category:
        base = base.where(WardrobeItem.category == category)
    if color:
        base = base.where(color == any_(WardrobeItem.dominant_colors))
    if laundry:
        base = base.where(WardrobeItem.laundry_status == laundry)
    if favorite is not None:
        base = base.where(WardrobeItem.is_favorite.is_(favorite))
    if not_worn_days:
        cutoff = date.today() - timedelta(days=not_worn_days)
        base = base.where(or_(WardrobeItem.last_worn_at.is_(None), WardrobeItem.last_worn_at < cutoff))
    total = db.scalar(select(func.count()).select_from(base.subquery()))
    order = {
        "recent": [WardrobeItem.created_at.desc()],
        "name": [WardrobeItem.name.asc()],
        "most_worn": [WardrobeItem.wear_count.desc(), WardrobeItem.name],
        "least_worn": [WardrobeItem.wear_count.asc(), WardrobeItem.last_worn_at.asc().nulls_first()],
        "last_worn": [WardrobeItem.last_worn_at.desc().nulls_last()],
    }.get(sort, [WardrobeItem.created_at.desc()])
    rows = db.scalars(base.order_by(*order, WardrobeItem.id).limit(limit).offset(offset)).all()
    return list(rows), int(total or 0), counts


def _store(db: Session, providers: Providers, user_id: uuid.UUID, kind: str, data: bytes, ctype: str,
           w: int | None, h: int | None, expires: datetime | None, provenance: dict) -> MediaObject:
    ext = {"image/jpeg": "jpg", "image/webp": "webp", "image/png": "png"}[ctype]
    key = f"u/{user_id}/{uuid.uuid4().hex}.{ext}"
    providers.storage.put(key, data, ctype)
    m = MediaObject(user_id=user_id, kind=kind, storage_key=key, content_type=ctype, size_bytes=len(data), width=w,
                    height=h, expires_at=expires, provenance=provenance)
    db.add(m)
    db.flush()
    return m


def analyze_image(db: Session, providers: Providers, user_id: uuid.UUID, data: bytes) -> dict:
    s = get_settings()
    try:
        processed = images.validate_and_normalize(data, s.max_upload_bytes)
    except images.ImageValidationError as exc:
        raise AppError(422, "invalid_image", str(exc)) from exc
    expires = datetime.now(UTC) + timedelta(hours=s.temp_upload_retention_hours)
    upload_group = uuid.uuid4()
    prov = {"source": "user_upload", "upload_group": str(upload_group), "exif_stripped": True}
    original = _store(db, providers, user_id, "temp_upload", processed.original_bytes, processed.original_type,
                      processed.width, processed.height, expires, prov)
    thumb_bytes, thumb_type = processed.thumb_bytes, "image/jpeg"
    image_for_analysis = processed.image
    background_removed = False
    t0 = time.perf_counter()
    status = "ok"
    try:
        cut = providers.background.remove(processed.image)
        if cut is not None:
            image_for_analysis = cut
            thumb_bytes, thumb_type = images.encode_thumbnail(cut)
            background_removed = True
    except Exception:  # noqa: BLE001 — provider failure must not block the flow
        log.warning("background removal failed", extra={"provider": providers.background.name})
        status = "background_failed"
    thumb = _store(db, providers, user_id, "temp_upload_thumb", thumb_bytes, thumb_type, None, None, expires,
                   {**prov, "background_removed": background_removed, "background_provider": providers.background.name})
    analysis: dict = {"provider": None, "attributes": {}, "warnings": []}
    if providers.vision is not None:
        try:
            analysis = providers.vision.analyze(image_for_analysis).to_dict()
        except Exception:  # noqa: BLE001
            log.warning("vision analysis failed", extra={"provider": getattr(providers.vision, "name", "?")})
            analysis["warnings"].append("Não consegui analisar a foto agora. Preencha os dados manualmente.")
            status = "vision_failed"
    else:
        analysis["warnings"].append("Análise automática desativada. Preencha os dados manualmente.")
    db.add(AIInteraction(user_id=user_id, task_type="garment_analysis", provider=analysis.get("provider") or "none",
                         model=None, latency_ms=int((time.perf_counter() - t0) * 1000), status=status))
    original.provenance = {**original.provenance, "thumb_id": str(thumb.id), "analysis": analysis}
    db.commit()
    return {"upload_id": original.id, "thumb_url": providers.storage.signed_url(thumb.storage_key), "analysis": analysis,
            "background_removed": background_removed,
            "retention": f"Se você não salvar a peça, a foto é apagada em até {s.temp_upload_retention_hours} h."}


def create_item(db: Session, providers: Providers, user_id: uuid.UUID, body: WardrobeItemCreate) -> WardrobeItem:
    data = body.model_dump(exclude={"upload_id", "ai_suggestions_accepted"})
    item = WardrobeItem(user_id=user_id, **data)
    if body.upload_id:
        original = db.get(MediaObject, body.upload_id)
        if original is None or original.user_id != user_id or original.kind != "temp_upload":
            raise AppError(404, "upload_not_found", "A foto enviada expirou ou não foi encontrada. Envie novamente.")
        thumb = db.get(MediaObject, uuid.UUID(original.provenance["thumb_id"])) if original.provenance.get("thumb_id") else None
        original.kind, original.expires_at = "garment_original", None
        item.image_original_id = original.id
        if thumb:
            thumb.kind, thumb.expires_at = "garment_thumb", None
            item.image_thumb_id = thumb.id
            if thumb.provenance.get("background_removed"):
                item.image_processed_id = thumb.id
        analysis = original.provenance.get("analysis") or {}
        item.ai_metadata = {"analysis": analysis, "accepted": body.ai_suggestions_accepted}
        item.image_processing_status = "done" if analysis.get("provider") else "manual"
        item.user_confirmed_metadata = True  # the user reviewed the form before saving
    db.add(item)
    db.commit()
    db.refresh(item)
    return item


def patch_item(db: Session, item: WardrobeItem, body: WardrobeItemPatch) -> WardrobeItem:
    data = body.model_dump(exclude_unset=True)
    if "archived" in data:
        item.archived_at = datetime.now(UTC) if data.pop("archived") else None
    for k, v in data.items():
        if v is None and k in ("name", "category", "formality", "warmth", "is_favorite", "laundry_status"):
            continue
        setattr(item, k, v if v is not None or k not in ("dominant_colors", "style_tags", "season_tags", "color_hex") else [])
    db.commit()
    db.refresh(item)
    return item


def delete_media(db: Session, providers: Providers, media_id: uuid.UUID | None) -> None:
    if not media_id:
        return
    m = db.get(MediaObject, media_id)
    if m:
        providers.storage.delete(m.storage_key)
        db.delete(m)


def delete_item_photos(db: Session, providers: Providers, item: WardrobeItem) -> int:
    ids = {item.image_original_id, item.image_processed_id, item.image_thumb_id} - {None}
    item.image_original_id = item.image_processed_id = item.image_thumb_id = None
    item.image_processing_status = "none"
    db.flush()
    for mid in ids:
        delete_media(db, providers, mid)
    return len(ids)


def delete_item(db: Session, providers: Providers, item: WardrobeItem) -> None:
    delete_item_photos(db, providers, item)
    # Outfits that used the item keep history only if complete; remove their link rows.
    for oi in db.scalars(select(OutfitItem).where(OutfitItem.wardrobe_item_id == item.id)).all():
        db.delete(oi)
    db.delete(item)
    db.commit()


def mark_worn(db: Session, user_id: uuid.UUID, items: list[WardrobeItem], worn_on: date, outfit_id: uuid.UUID | None = None) -> None:
    for item in items:
        exists = db.scalar(select(WearEvent.id).where(WearEvent.wardrobe_item_id == item.id, WearEvent.worn_on == worn_on))
        if exists:  # idempotent per day
            continue
        db.add(WearEvent(user_id=user_id, wardrobe_item_id=item.id, outfit_id=outfit_id, worn_on=worn_on))
        item.wear_count += 1
        if item.last_worn_at is None or worn_on > item.last_worn_at:
            item.last_worn_at = worn_on
    db.commit()


def wear_history(db: Session, item_id: uuid.UUID, limit: int = 30) -> list[date]:
    return list(db.scalars(select(WearEvent.worn_on).where(WearEvent.wardrobe_item_id == item_id)
                           .order_by(WearEvent.worn_on.desc()).limit(limit)).all())


def image_bytes(providers: Providers, key: str) -> io.BytesIO:
    return io.BytesIO(providers.storage.get(key))
