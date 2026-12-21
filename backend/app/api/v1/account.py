"""Auth, profile, measurements, consents, catalogs."""

from __future__ import annotations

import uuid
from datetime import UTC, datetime
from decimal import Decimal

from fastapi import APIRouter, Request
from sqlalchemy import delete, select

from app.config import get_settings
from app.deps import DB, CurrentUser, parse_uuid
from app.domain import (
    CATEGORIES,
    COLORS,
    COMFORT_REQUIREMENTS,
    CONSENT_PURPOSES,
    CURRENT_CONSENT_VERSION,
    FEEDBACK_TYPES,
    FITS,
    LAUNDRY_STATUSES,
    MEASUREMENT_KEYS,
    OCCASIONS,
    PATTERNS,
    SEASONS,
    STYLE_GOALS,
    STYLE_TAGS,
    SUBCATEGORIES,
)
from app.errors import AppError, not_found
from app.models import BodyMeasurement, BrandSizeReference, StyleProfile
from app.providers.weather import CITIES_BY_CODE, list_cities
from app.ratelimit import limiter
from app.schemas import (
    BrandSizeRefIn,
    BrandSizeRefOut,
    ConsentIn,
    LoginIn,
    MeasurementOut,
    MeasurementsIn,
    MeOut,
    MePatch,
    RefreshIn,
    RegisterIn,
    StyleProfileIn,
    StyleProfileOut,
    TokenOut,
)
from app.services import audit, auth, consent
from app.services.sizing import to_cm

router = APIRouter()


def _client_key(request: Request, suffix: str) -> str:
    return f"{suffix}:{request.client.host if request.client else 'unknown'}"


@router.post("/auth/register", response_model=TokenOut, status_code=201, tags=["auth"])
def register(body: RegisterIn, request: Request, db: DB):
    limiter.check(_client_key(request, "auth"), get_settings().rate_limit_auth_per_minute)
    if not (body.accept_terms and body.accept_privacy):
        raise AppError(422, "consent_required", "Para criar a conta é preciso aceitar os termos e a política de privacidade.")
    return auth.register(db, body.email, body.password, body.display_name)


@router.post("/auth/login", response_model=TokenOut, tags=["auth"])
def login(body: LoginIn, request: Request, db: DB):
    limiter.check(_client_key(request, "auth"), get_settings().rate_limit_auth_per_minute)
    limiter.check(f"login:{body.email.lower()}", get_settings().rate_limit_auth_per_minute)
    return auth.login(db, body.email, body.password)


@router.post("/auth/refresh", response_model=TokenOut, tags=["auth"])
def refresh(body: RefreshIn, request: Request, db: DB):
    limiter.check(_client_key(request, "refresh"), get_settings().rate_limit_auth_per_minute * 3)
    return auth.refresh(db, body.refresh_token)


@router.post("/auth/logout", status_code=204, tags=["auth"])
def logout(body: RefreshIn, db: DB):
    auth.logout(db, body.refresh_token)


def _me(db, user) -> MeOut:
    sp = db.scalar(select(StyleProfile).where(StyleProfile.user_id == user.id))
    return MeOut.model_validate(user, from_attributes=True).model_copy(update={
        "onboarding_completed": bool(sp and sp.onboarding_completed_at),
        "consents": consent.current(db, user.id),
    })


@router.get("/me", response_model=MeOut, tags=["perfil"])
def me(user: CurrentUser, db: DB):
    return _me(db, user)


@router.patch("/me/profile", response_model=MeOut, tags=["perfil"])
def patch_me(body: MePatch, user: CurrentUser, db: DB):
    data = body.model_dump(exclude_unset=True)
    if data.get("city_code") and data["city_code"] not in CITIES_BY_CODE:
        raise AppError(422, "validation_error", "Cidade não encontrada na lista.")
    for k, v in data.items():
        setattr(user, k, v)
    db.commit()
    return _me(db, user)


@router.get("/me/style-profile", response_model=StyleProfileOut, tags=["perfil"])
def get_style(user: CurrentUser, db: DB):
    sp = db.scalar(select(StyleProfile).where(StyleProfile.user_id == user.id))
    if sp is None:
        sp = StyleProfile(user_id=user.id)
        db.add(sp)
        db.commit()
    return StyleProfileOut.model_validate(sp, from_attributes=True)


@router.put("/me/style-profile", response_model=StyleProfileOut, tags=["perfil"])
def put_style(body: StyleProfileIn, user: CurrentUser, db: DB):
    sp = db.scalar(select(StyleProfile).where(StyleProfile.user_id == user.id)) or StyleProfile(user_id=user.id)
    for k, v in body.model_dump(exclude={"mark_onboarding_complete"}).items():
        setattr(sp, k, v)
    if body.mark_onboarding_complete and sp.onboarding_completed_at is None:
        sp.onboarding_completed_at = datetime.now(UTC)
    db.add(sp)
    db.commit()
    db.refresh(sp)
    return StyleProfileOut.model_validate(sp, from_attributes=True)


def _measurements(db, user_id) -> list[MeasurementOut]:
    rows = db.scalars(select(BodyMeasurement).where(BodyMeasurement.user_id == user_id)).all()
    order = list(MEASUREMENT_KEYS)
    return [MeasurementOut(key=r.measurement_key, label=MEASUREMENT_KEYS[r.measurement_key]["label"], value=float(r.value),
                           unit=r.unit, measured_at=r.measured_at, note=r.note)
            for r in sorted(rows, key=lambda r: order.index(r.measurement_key))]


@router.get("/me/measurements", response_model=list[MeasurementOut], tags=["perfil"])
def get_measurements(user: CurrentUser, db: DB):
    return _measurements(db, user.id)


@router.put("/me/measurements", response_model=list[MeasurementOut], tags=["perfil"])
def put_measurements(body: MeasurementsIn, user: CurrentUser, db: DB):
    for m in body.measurements:
        expected = MEASUREMENT_KEYS[m.key]["unit"]
        if expected == "kg" and m.unit != "kg":
            raise AppError(422, "validation_error", "Peso deve ser informado em kg.")
        if expected == "cm" and m.unit == "kg":
            raise AppError(422, "validation_error", f"{MEASUREMENT_KEYS[m.key]['label']} deve ser em cm ou polegadas.")
        value = m.value if m.unit == "kg" else to_cm(m.value, m.unit)
        row = db.scalar(select(BodyMeasurement).where(BodyMeasurement.user_id == user.id, BodyMeasurement.measurement_key == m.key))
        if row is None:
            row = BodyMeasurement(user_id=user.id, measurement_key=m.key)
            db.add(row)
        row.value, row.unit = Decimal(str(round(value, 1))), expected
        row.measured_at, row.note = m.measured_at, m.note
    if body.remove_keys:
        db.execute(delete(BodyMeasurement).where(BodyMeasurement.user_id == user.id, BodyMeasurement.measurement_key.in_(body.remove_keys)))
    audit.record(db, user.id, "measurements_updated", count=len(body.measurements), removed=len(body.remove_keys))
    db.commit()
    return _measurements(db, user.id)


@router.get("/me/size-references", response_model=list[BrandSizeRefOut], tags=["perfil"])
def list_refs(user: CurrentUser, db: DB):
    return db.scalars(select(BrandSizeReference).where(BrandSizeReference.user_id == user.id).order_by(BrandSizeReference.brand)).all()


@router.post("/me/size-references", response_model=BrandSizeRefOut, status_code=201, tags=["perfil"])
def add_ref(body: BrandSizeRefIn, user: CurrentUser, db: DB):
    r = BrandSizeReference(user_id=user.id, **body.model_dump())
    db.add(r)
    db.commit()
    return r


@router.delete("/me/size-references/{ref_id}", status_code=204, tags=["perfil"])
def del_ref(ref_id: str, user: CurrentUser, db: DB):
    r = db.get(BrandSizeReference, parse_uuid(ref_id))
    if r is None or r.user_id != user.id:
        raise not_found("Referência")
    db.delete(r)
    db.commit()


@router.get("/me/consents", tags=["privacidade"])
def get_consents(user: CurrentUser, db: DB):
    state = consent.current(db, user.id)
    return {"version": CURRENT_CONSENT_VERSION,
            "purposes": [{"purpose": p, "label": label, "granted": state[p]} for p, label in CONSENT_PURPOSES.items()]}


@router.put("/me/consents", tags=["privacidade"])
def put_consent(body: ConsentIn, user: CurrentUser, db: DB):
    if body.purpose in ("terms", "privacy_policy") and not body.granted:
        raise AppError(422, "consent_required", "Para revogar termos ou política, exclua a conta em Privacidade.")
    consent.set_consent(db, user.id, body.purpose, body.granted)
    db.commit()
    return get_consents(user, db)


@router.get("/catalog", tags=["catálogo"])
def catalog():
    """Controlled vocabularies (labels in pt-BR) so the app never hardcodes them."""
    return {
        "categories": [{"key": k, "label": v, "subcategories": SUBCATEGORIES[k]} for k, v in CATEGORIES.items()],
        "occasions": [{"key": k, "label": v["label"], "formality": list(v["formality"])} for k, v in OCCASIONS.items()],
        "colors": [{"key": k, "label": v[0], "hex": v[1], "family": v[2]} for k, v in COLORS.items()],
        "fits": [{"key": k, "label": v} for k, v in FITS.items()],
        "patterns": [{"key": k, "label": v} for k, v in PATTERNS.items()],
        "seasons": [{"key": k, "label": v} for k, v in SEASONS.items()],
        "style_tags": STYLE_TAGS,
        "style_goals": STYLE_GOALS,
        "comfort_requirements": COMFORT_REQUIREMENTS,
        "measurements": [{"key": k, **v} for k, v in MEASUREMENT_KEYS.items()],
        "laundry_statuses": [{"key": k, "label": v} for k, v in LAUNDRY_STATUSES.items()],
        "feedback_types": [{"key": k, "label": v} for k, v in FEEDBACK_TYPES.items()],
        "cities": list_cities(),
    }


_ = uuid
