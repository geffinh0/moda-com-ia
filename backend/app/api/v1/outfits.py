from __future__ import annotations

from fastapi import APIRouter, Query

from app.config import get_settings
from app.deps import DB, CurrentUser, ProvidersDep, parse_uuid
from app.errors import AppError
from app.ratelimit import limiter
from app.schemas import FeedbackIn, OutfitCreateIn, OutfitOut, OutfitStatusIn, RecommendIn, RecommendOut, SwapIn, SwapOptionsOut
from app.services import outfits as svc

router = APIRouter(prefix="/outfits", tags=["looks"])


@router.post("/recommend", response_model=RecommendOut)
def recommend(body: RecommendIn, user: CurrentUser, db: DB, p: ProvidersDep):
    outfits, weather, wstatus, excluded, weights, message, missing = svc.recommend(
        db, p, user, occasion=body.occasion, location=body.location, exclude_outfit_ids=body.exclude_outfit_ids,
        required_item_id=body.required_item_id, limit=body.limit, for_date=body.for_date)
    if missing:
        message = (message or "") + f" Faltam: {', '.join(missing)}."
    return RecommendOut(outfits=[svc.to_out(db, p, o) for o in outfits], weather=weather.to_dict() if weather else None,
                        weather_status=wstatus, excluded_counts=excluded, weights=weights.as_dict(), message=message)


@router.get("", response_model=list[OutfitOut])
def list_outfits(user: CurrentUser, db: DB, p: ProvidersDep,
                 status: str | None = Query(None, pattern="^(suggested|saved|rejected|worn)$"),
                 limit: int = Query(20, ge=1, le=100), offset: int = Query(0, ge=0)):
    return [svc.to_out(db, p, o) for o in svc.history(db, user.id, status, limit, offset)]


@router.post("", response_model=OutfitOut, status_code=201)
def create(body: OutfitCreateIn, user: CurrentUser, db: DB, p: ProvidersDep):
    return svc.to_out(db, p, svc.create_manual(db, user.id, body.title, body.occasion, body.items))


@router.get("/{outfit_id}", response_model=OutfitOut)
def get(outfit_id: str, user: CurrentUser, db: DB, p: ProvidersDep):
    return svc.to_out(db, p, svc.get_outfit(db, user.id, parse_uuid(outfit_id, "Look")))


@router.post("/{outfit_id}/status", response_model=OutfitOut)
def set_status(outfit_id: str, body: OutfitStatusIn, user: CurrentUser, db: DB, p: ProvidersDep):
    o = svc.get_outfit(db, user.id, parse_uuid(outfit_id, "Look"))
    return svc.to_out(db, p, svc.set_status(db, user.id, o, body.action, body.worn_on))


@router.post("/{outfit_id}/feedback", status_code=201)
def feedback(outfit_id: str, body: FeedbackIn, user: CurrentUser, db: DB):
    o = svc.get_outfit(db, user.id, parse_uuid(outfit_id, "Look"))
    svc.add_feedback(db, user.id, o, body.feedback_type, body.wardrobe_item_id, body.comment)
    return {"ok": True, "message": "Obrigado! Vou considerar isso nas próximas sugestões."}


@router.get("/{outfit_id}/swap-options", response_model=SwapOptionsOut)
def swap_options(outfit_id: str, role: str, user: CurrentUser, db: DB, p: ProvidersDep):
    o = svc.get_outfit(db, user.id, parse_uuid(outfit_id, "Look"))
    return SwapOptionsOut(role=role, options=svc.swap_options(db, p, user, o, role))


@router.post("/{outfit_id}/swap-item", response_model=OutfitOut)
def swap(outfit_id: str, body: SwapIn, user: CurrentUser, db: DB, p: ProvidersDep):
    o = svc.get_outfit(db, user.id, parse_uuid(outfit_id, "Look"))
    new_id = body.replacement_item_id
    if new_id is None:
        options = svc.swap_options(db, p, user, o, body.role)
        if not options:
            raise AppError(422, "no_alternatives", "Não há outra peça disponível para trocar.")
        new_id = parse_uuid(options[0]["item"]["id"])
    return svc.to_out(db, p, svc.apply_swap(db, p, user, o, body.role, new_id))


@router.post("/{outfit_id}/explain-ai")
def explain_ai(outfit_id: str, user: CurrentUser, db: DB, p: ProvidersDep):
    limiter.check(f"ai:{user.id}", get_settings().rate_limit_ai_per_minute)
    o = svc.get_outfit(db, user.id, parse_uuid(outfit_id, "Look"))
    return svc.explain_with_ai(db, p, user, o)
