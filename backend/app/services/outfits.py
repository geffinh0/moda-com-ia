"""Glue between the database, weather, feedback and the deterministic outfit engine."""

from __future__ import annotations

import logging
import time
import uuid
from datetime import UTC, date, datetime, timedelta

from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import get_settings
from app.domain import OCCASIONS
from app.errors import AppError, not_found
from app.models import AIInteraction, ColorProfile, Outfit, OutfitFeedback, OutfitItem, StyleProfile, User, WardrobeItem
from app.providers.language import ChatMessage, LanguageProviderError
from app.providers.registry import Providers
from app.providers.weather import WeatherProviderError, WeatherReading
from app.schemas import LocationIn, OutfitItemOut, OutfitOut
from app.services import consent
from app.services import wardrobe as wardrobe_svc
from app.services.color_analysis import wardrobe_keys_from_palette
from app.services.outfit_engine import engine as eng

log = logging.getLogger("outfits")

ROLE_ORDER = {"outerwear": 0, "top": 1, "one_piece": 1, "bottom": 2, "shoes": 3, "bag": 4, "accessory": 5}


def engine_weights() -> eng.EngineWeights:
    return eng.EngineWeights()


def profile_view(db: Session, user_id: uuid.UUID) -> eng.ProfileView:
    sp = db.scalar(select(StyleProfile).where(StyleProfile.user_id == user_id))
    cp = db.scalars(select(ColorProfile).where(ColorProfile.user_id == user_id).order_by(ColorProfile.created_at.desc()).limit(1)).first()
    pv = eng.ProfileView()
    if sp:
        pv = eng.ProfileView(
            preferred_style_tags=list(sp.preferred_style_tags), disliked_style_tags=list(sp.disliked_style_tags),
            preferred_fit=list(sp.preferred_fit), preferred_colors=list(sp.preferred_colors),
            avoided_colors=list(sp.avoided_colors), avoided_categories=list(sp.avoided_categories),
            comfort_requirements=list(sp.comfort_requirements),
        )
    if cp:
        pv.palette_colors = wardrobe_keys_from_palette(cp.palette_data)
    return pv


def feedback_signals(db: Session, user_id: uuid.UUID, occasion: str | None) -> eng.FeedbackSignals:
    since = datetime.now(UTC) - timedelta(days=90)
    rows = db.scalars(select(OutfitFeedback).where(OutfitFeedback.user_id == user_id, OutfitFeedback.created_at >= since)).all()
    fb = eng.FeedbackSignals()
    formal = warm = 0
    item_hits: dict[uuid.UUID, int] = {}
    outfit_ids_disliked: set[uuid.UUID] = set()
    for r in rows:
        if r.feedback_type in ("too_formal", "too_casual") and (occasion is None or r.occasion == occasion):
            formal += -1 if r.feedback_type == "too_formal" else 1
        elif r.feedback_type in ("too_warm", "too_cold"):
            warm += -1 if r.feedback_type == "too_warm" else 1
        elif r.feedback_type in ("dislike", "not_comfortable", "not_my_style") and r.wardrobe_item_id:
            item_hits[r.wardrobe_item_id] = item_hits.get(r.wardrobe_item_id, 0) + 1
        if r.feedback_type in ("dislike", "not_my_style") and not r.wardrobe_item_id:
            outfit_ids_disliked.add(r.outfit_id)
    fb.formality_offset = max(-1.0, min(1.0, 0.5 * formal))
    fb.warmth_offset = max(-1.0, min(1.0, 0.5 * warm))
    fb.item_penalty = {k: min(0.6, 0.2 * v) for k, v in item_hits.items()}
    rejected = db.scalars(select(Outfit).where(Outfit.user_id == user_id, Outfit.created_at >= since,
                                               (Outfit.status == "rejected") | Outfit.id.in_(outfit_ids_disliked or {uuid.uuid4()}))).all()
    fb.rejected_signatures = {frozenset(oi.wardrobe_item_id for oi in o.items if oi.role != "bag") for o in rejected}
    return fb


def resolve_weather(providers: Providers, user: User, location: LocationIn | None) -> tuple[WeatherReading | None, str]:
    if not providers.weather.enabled:
        return None, "not_configured"
    try:
        if location and location.latitude is not None and location.longitude is not None:
            return providers.weather.for_coordinates(location.latitude, location.longitude), "ok"
        code = (location.city_code if location else None) or user.city_code
        if not code:
            return None, "no_location"
        return providers.weather.for_city(code), "ok"
    except WeatherProviderError as exc:
        log.warning("weather unavailable: %s", exc)
        return None, "unavailable"


def weather_view(w: WeatherReading | None) -> eng.WeatherView | None:
    if w is None:
        return None
    rainy = w.condition in ("chuva", "chuva_fraca", "tempestade") or (w.precipitation_probability or 0) >= 50 \
        or (w.precipitation_mm_next_hours or 0) >= 1.0
    return eng.WeatherView(temperature_c=w.temperature_c, min_c=w.min_c, max_c=w.max_c, rainy=rainy)


def _signature_of(o: Outfit) -> frozenset:
    return frozenset(oi.wardrobe_item_id for oi in o.items if oi.role != "bag")


def recommend(db: Session, providers: Providers, user: User, *, occasion: str, location: LocationIn | None,
              exclude_outfit_ids: list[uuid.UUID], required_item_id: uuid.UUID | None, limit: int, for_date: date | None):
    today = for_date or date.today()
    items = db.scalars(select(WardrobeItem).where(WardrobeItem.user_id == user.id)).all()
    weather, weather_status = resolve_weather(providers, user, location)
    excluded = db.scalars(select(Outfit).where(Outfit.id.in_(exclude_outfit_ids or [uuid.uuid4()]), Outfit.user_id == user.id)).all()
    ctx = eng.Context(occasion=occasion, today=today, weather=weather_view(weather),
                      exclude_signatures={_signature_of(o) for o in excluded}, required_item_id=required_item_id)
    views = [wardrobe_svc.to_view(i, today) for i in items]
    pv = profile_view(db, user.id)
    fb = feedback_signals(db, user.id, occasion)
    weights = engine_weights()
    try:
        cands, excluded_counts = eng.generate(views, pv, ctx, fb, weights, limit=limit)
    except eng.NotEnoughItems as exc:
        msg = "Cadastre pelo menos uma parte de cima e uma de baixo (ou uma peça única) disponíveis para eu montar looks."
        return [], weather, weather_status, {}, weights, msg, exc.missing
    if not cands:
        return [], weather, weather_status, excluded_counts, weights, \
            "Não encontrei novas combinações com as peças disponíveis. Tente outra ocasião ou libere peças da lavanderia.", []
    outfits = []
    for c in cands:
        alts = {role: [a for a, _ in eng.alternatives_for(c, role, views, pv, ctx, fb, weights, limit=2)]
                for role in c.items if role != "bag"}
        explanation = eng.explain(c, alts, weather is not None)
        o = Outfit(user_id=user.id, occasion=occasion, weather_context=weather.to_dict() if weather else None,
                   recommendation_reason=explanation, score_breakdown={"score": c.score, "signals": c.signals},
                   missing_roles=c.missing_roles, source="engine", status="suggested",
                   title=f"Look para {OCCASIONS[occasion]['label'].lower()}")
        for role, iv in sorted(c.items.items(), key=lambda kv: ROLE_ORDER.get(kv[0], 9)):
            o.items.append(OutfitItem(user_id=user.id, wardrobe_item_id=iv.id, role=role, sort_order=ROLE_ORDER.get(role, 9)))
        db.add(o)
        outfits.append(o)
    db.commit()
    return outfits, weather, weather_status, excluded_counts, weights, None, []


def get_outfit(db: Session, user_id: uuid.UUID, outfit_id: uuid.UUID) -> Outfit:
    o = db.get(Outfit, outfit_id)
    if o is None or o.user_id != user_id:
        raise not_found("Look")
    return o


def to_out(db: Session, providers: Providers, o: Outfit) -> OutfitOut:
    items = [OutfitItemOut(role=oi.role, role_label=eng.ROLE_LABELS.get(oi.role, oi.role),
                           item=wardrobe_svc.to_out(db, providers, oi.item)) for oi in o.items]
    return OutfitOut(
        id=o.id, title=o.title, occasion=o.occasion,
        occasion_label=OCCASIONS[o.occasion]["label"] if o.occasion in OCCASIONS else None,
        status=o.status, source=o.source, score=(o.score_breakdown or {}).get("score"),
        signals=(o.score_breakdown or {}).get("signals", {}), explanation=o.recommendation_reason or {},
        items=items, missing_roles=list(o.missing_roles or []), weather=o.weather_context, saved_at=o.saved_at,
        worn_on=o.worn_on, created_at=o.created_at,
    )


def set_status(db: Session, user_id: uuid.UUID, o: Outfit, action: str, worn_on: date | None) -> Outfit:
    now = datetime.now(UTC)
    if action == "save":
        o.status, o.saved_at = "saved", now
    elif action == "unsave":
        o.status, o.saved_at = "suggested", None
    elif action == "reject":
        o.status = "rejected"
    elif action == "wear":
        day = worn_on or date.today()
        o.status, o.worn_on = "worn", day
        o.saved_at = o.saved_at or now
        wardrobe_svc.mark_worn(db, user_id, [oi.item for oi in o.items], day, o.id)
    db.commit()
    return o


def add_feedback(db: Session, user_id: uuid.UUID, o: Outfit, ftype: str, item_id: uuid.UUID | None, comment: str | None) -> None:
    if item_id and item_id not in {oi.wardrobe_item_id for oi in o.items}:
        raise AppError(422, "item_not_in_outfit", "Esta peça não faz parte do look.")
    db.add(OutfitFeedback(user_id=user_id, outfit_id=o.id, wardrobe_item_id=item_id, feedback_type=ftype,
                          feedback_value=comment, occasion=o.occasion))
    if ftype == "dislike" and not item_id and o.status == "suggested":
        o.status = "rejected"
    db.commit()


def _context_for(db: Session, providers: Providers, user: User, o: Outfit):
    today = date.today()
    items = db.scalars(select(WardrobeItem).where(WardrobeItem.user_id == user.id)).all()
    views = [wardrobe_svc.to_view(i, today) for i in items]
    by_id = {v.id: v for v in views}
    cand = eng.Candidate(items={oi.role: by_id[oi.wardrobe_item_id] for oi in o.items if oi.wardrobe_item_id in by_id})
    w = o.weather_context
    wv = eng.WeatherView(temperature_c=w["temperature_c"], min_c=w.get("min_c"), max_c=w.get("max_c"),
                         rainy=w.get("condition") in ("chuva", "chuva_fraca", "tempestade")) if w else None
    ctx = eng.Context(occasion=o.occasion or "casual", today=today, weather=wv)
    return cand, views, ctx


def swap_options(db: Session, providers: Providers, user: User, o: Outfit, role: str) -> list[dict]:
    cand, views, ctx = _context_for(db, providers, user, o)
    if role not in cand.items:
        raise AppError(422, "role_not_in_outfit", "Este look não tem peça nesse papel.")
    pv, fb = profile_view(db, user.id), feedback_signals(db, user.id, o.occasion)
    alts = eng.alternatives_for(cand, role, views, pv, ctx, fb, engine_weights(), limit=6)
    items = {i.id: i for i in db.scalars(select(WardrobeItem).where(WardrobeItem.id.in_([a.id for a, _ in alts] or [uuid.uuid4()])))}
    return [{"item": wardrobe_svc.to_out(db, providers, items[a.id]).model_dump(mode="json"), "score": s} for a, s in alts]


def apply_swap(db: Session, providers: Providers, user: User, o: Outfit, role: str, new_item_id: uuid.UUID) -> Outfit:
    options = swap_options(db, providers, user, o, role)
    if str(new_item_id) not in {opt["item"]["id"] for opt in options}:
        raise AppError(422, "invalid_swap", "Essa peça não está disponível para esta troca.")
    cand, views, ctx = _context_for(db, providers, user, o)
    by_id = {v.id: v for v in views}
    cand.items[role] = by_id[new_item_id]
    pv, fb, w = profile_view(db, user.id), feedback_signals(db, user.id, o.occasion), engine_weights()
    median = sorted(v.wear_count for v in views)[len(views) // 2] if views else 0
    eng._score(cand, pv, ctx, fb, w, median)  # noqa: SLF001 — rescoring the edited look
    alts = {r: [a for a, _ in eng.alternatives_for(cand, r, views, pv, ctx, fb, w, limit=2)] for r in cand.items if r != "bag"}
    for oi in o.items:
        if oi.role == role:
            oi.wardrobe_item_id = new_item_id
    db.flush()
    db.expire(o, ["items"])
    old_source = (o.recommendation_reason or {}).get("source")
    o.recommendation_reason = {**eng.explain(cand, alts, o.weather_context is not None), "swapped_role": role,
                               "previous_source": old_source}
    o.score_breakdown = {"score": cand.score, "signals": cand.signals}
    db.commit()
    db.refresh(o)
    return o


# ---------------------------------------------------------------- optional AI rephrasing


class AIExplanation(BaseModel):
    resumo: str = Field(min_length=20, max_length=420)
    dica_extra: str = Field(default="", max_length=200)


def explain_with_ai(db: Session, providers: Providers, user: User, o: Outfit) -> dict:
    consent.require(db, user.id, "ai_text_processing")
    lp = providers.language
    if not lp.available():
        raise AppError(503, "ai_unavailable", "O modelo de linguagem não está configurado. A explicação por regras continua válida.")
    base = o.recommendation_reason or {}
    pieces = [f"{p['role_label']}: {p['name']}" for p in base.get("pecas", [])]
    facts = base.get("por_que_funciona", []) + base.get("condicoes", [])
    prompt = ("Reescreva a explicação deste look em português do Brasil, em 2 frases calorosas e objetivas. "
              "Use SOMENTE estas peças e fatos; não invente peças, marcas, clima ou tamanhos.\n"
              f"Peças: {'; '.join(pieces)}\nFatos: {' '.join(facts)}")
    t0 = time.perf_counter()
    status = "ok"
    try:
        parsed, res = lp.structured([ChatMessage("system", "Você é um stylist pessoal respeitoso. Responda só em JSON."),
                                     ChatMessage("user", prompt)], AIExplanation, max_tokens=220, temperature=0.3)
        other_names = [i.name.lower() for i in db.scalars(select(WardrobeItem).where(WardrobeItem.user_id == user.id))
                       if i.id not in {oi.wardrobe_item_id for oi in o.items} and len(i.name) > 5]
        text = (parsed.resumo + " " + parsed.dica_extra).lower()
        if any(n in text for n in other_names):
            status = "rejected_grounding"
            raise LanguageProviderError("texto citou peça fora do look")
    except LanguageProviderError as exc:
        status = status if status != "ok" else "failed"
        db.add(AIInteraction(user_id=user.id, task_type="outfit_explanation", provider=lp.name, model=lp.model,
                             latency_ms=int((time.perf_counter() - t0) * 1000), status=status))
        db.commit()
        raise AppError(502, "ai_failed", "A IA não conseguiu gerar uma explicação confiável agora. Mantive a explicação por regras.") from exc
    db.add(AIInteraction(user_id=user.id, task_type="outfit_explanation", provider=lp.name, model=lp.model,
                         latency_ms=res.latency_ms, status=status, token_usage=res.usage or None))
    o.recommendation_reason = {**base, "ai": {"resumo": parsed.resumo, "dica_extra": parsed.dica_extra,
                                              "model": lp.model, "generated_at": datetime.now(UTC).isoformat()}}
    db.commit()
    return o.recommendation_reason["ai"]


def create_manual(db: Session, user_id: uuid.UUID, title: str | None, occasion: str | None, items: list[dict]) -> Outfit:
    if occasion is not None and occasion not in OCCASIONS:
        raise AppError(422, "validation_error", "Ocasião inválida.")
    o = Outfit(user_id=user_id, title=title, occasion=occasion, source="manual", status="saved",
               saved_at=datetime.now(UTC), recommendation_reason={"source": "manual"})
    for idx, entry in enumerate(items):
        try:
            item_id = uuid.UUID(str(entry.get("wardrobe_item_id")))
        except ValueError as exc:
            raise AppError(422, "validation_error", "Peça inválida.") from exc
        wardrobe_svc.get_item(db, user_id, item_id)
        role = entry.get("role") or "top"
        if role not in eng.ROLE_LABELS:
            raise AppError(422, "validation_error", "Papel da peça inválido.")
        o.items.append(OutfitItem(user_id=user_id, wardrobe_item_id=item_id, role=role, sort_order=idx))
    db.add(o)
    db.commit()
    return o


def history(db: Session, user_id: uuid.UUID, status: str | None, limit: int, offset: int) -> list[Outfit]:
    q = select(Outfit).where(Outfit.user_id == user_id)
    q = q.where(Outfit.status == status) if status else q.where(Outfit.status.in_(["saved", "worn"]))
    return list(db.scalars(q.order_by(Outfit.created_at.desc()).limit(limit).offset(offset)).unique().all())


_ = get_settings
