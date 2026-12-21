from __future__ import annotations

from datetime import date

from fastapi import APIRouter, File, Query, UploadFile

from app.config import get_settings
from app.deps import DB, CurrentUser, ProvidersDep, parse_uuid
from app.errors import AppError
from app.ratelimit import limiter
from app.schemas import AnalyzeImageOut, MarkWornIn, WardrobeItemCreate, WardrobeItemOut, WardrobeItemPatch, WardrobePage
from app.services import consent, insights
from app.services import wardrobe as svc

router = APIRouter(prefix="/wardrobe", tags=["guarda-roupa"])


@router.get("", response_model=WardrobePage)
def list_wardrobe(user: CurrentUser, db: DB, p: ProvidersDep,
                  q: str | None = Query(None, max_length=60), category: str | None = None, color: str | None = None,
                  laundry: str | None = None, favorite: bool | None = None, archived: bool = False,
                  not_worn_days: int | None = Query(None, ge=1, le=3650),
                  sort: str = Query("recent", pattern="^(recent|name|most_worn|least_worn|last_worn)$"),
                  limit: int = Query(30, ge=1, le=100), offset: int = Query(0, ge=0)):
    rows, total, counts = svc.list_items(db, user.id, q=q, category=category, color=color, laundry=laundry, favorite=favorite,
                                         archived=archived, not_worn_days=not_worn_days, sort=sort, limit=limit, offset=offset)
    return WardrobePage(items=[svc.to_out(db, p, r) for r in rows], total=total, limit=limit, offset=offset, counts_by_category=counts)


@router.post("", response_model=WardrobeItemOut, status_code=201)
def create(body: WardrobeItemCreate, user: CurrentUser, db: DB, p: ProvidersDep):
    return svc.to_out(db, p, svc.create_item(db, p, user.id, body))


@router.post("/analyze-image", response_model=AnalyzeImageOut, status_code=201)
async def analyze_image(user: CurrentUser, db: DB, p: ProvidersDep, file: UploadFile = File(...)):
    consent.require(db, user.id, "garment_image_processing")
    limiter.check(f"img:{user.id}", get_settings().rate_limit_ai_per_minute)
    max_bytes = get_settings().max_upload_bytes
    data = await file.read(max_bytes + 1)
    if len(data) > max_bytes:
        raise AppError(413, "too_large", f"Imagem maior que {max_bytes // (1024 * 1024)} MB.")
    return svc.analyze_image(db, p, user.id, data)


@router.get("/insights")
def wardrobe_insights(user: CurrentUser, db: DB):
    return insights.wardrobe_insights(db, user.id)


@router.get("/{item_id}", response_model=WardrobeItemOut)
def get(item_id: str, user: CurrentUser, db: DB, p: ProvidersDep):
    return svc.to_out(db, p, svc.get_item(db, user.id, parse_uuid(item_id, "Peça")))


@router.get("/{item_id}/history")
def history(item_id: str, user: CurrentUser, db: DB):
    item = svc.get_item(db, user.id, parse_uuid(item_id, "Peça"))
    return {"item_id": str(item.id), "wear_count": item.wear_count, "worn_on": [d.isoformat() for d in svc.wear_history(db, item.id)]}


@router.patch("/{item_id}", response_model=WardrobeItemOut)
def patch(item_id: str, body: WardrobeItemPatch, user: CurrentUser, db: DB, p: ProvidersDep):
    item = svc.get_item(db, user.id, parse_uuid(item_id, "Peça"))
    return svc.to_out(db, p, svc.patch_item(db, item, body))


@router.delete("/{item_id}", status_code=204)
def delete(item_id: str, user: CurrentUser, db: DB, p: ProvidersDep):
    svc.delete_item(db, p, svc.get_item(db, user.id, parse_uuid(item_id, "Peça")))


@router.post("/{item_id}/mark-worn", response_model=WardrobeItemOut)
def mark_worn(item_id: str, body: MarkWornIn, user: CurrentUser, db: DB, p: ProvidersDep):
    item = svc.get_item(db, user.id, parse_uuid(item_id, "Peça"))
    day = body.worn_on or date.today()
    if day > date.today():
        raise AppError(422, "validation_error", "A data de uso não pode estar no futuro.")
    svc.mark_worn(db, user.id, [item], day)
    db.refresh(item)
    return svc.to_out(db, p, item)


@router.delete("/{item_id}/photos", status_code=204)
def delete_photos(item_id: str, user: CurrentUser, db: DB, p: ProvidersDep):
    item = svc.get_item(db, user.id, parse_uuid(item_id, "Peça"))
    svc.delete_item_photos(db, p, item)
    db.commit()
