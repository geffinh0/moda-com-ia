"""Explicit request/response schemas (API contract: docs/API.md)."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator

from app.domain import (
    CATEGORIES,
    COLORS,
    CONSENT_PURPOSES,
    FEEDBACK_TYPES,
    FITS,
    LAUNDRY_STATUSES,
    MEASUREMENT_KEYS,
    OCCASIONS,
    PATTERNS,
    SEASONS,
)


class ORM(BaseModel):
    model_config = ConfigDict(from_attributes=True)


def _check_all(values: list[str], allowed, what: str) -> list[str]:
    bad = [v for v in values if v not in allowed]
    if bad:
        raise ValueError(f"{what} inválido(s): {bad}")
    # de-duplicate, keep order
    return list(dict.fromkeys(values))


Tag = Field(default_factory=list, max_length=20)

# ------------------------------------------------------------------ auth


class RegisterIn(BaseModel):
    email: EmailStr
    password: str = Field(min_length=10, max_length=128)
    display_name: str | None = Field(default=None, max_length=80)
    accept_terms: bool
    accept_privacy: bool

    @field_validator("password")
    @classmethod
    def _strength(cls, v: str) -> str:
        if v.lower() == v or not any(c.isdigit() for c in v):
            raise ValueError("Use ao menos 10 caracteres, com letra maiúscula e número.")
        return v


class LoginIn(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=128)


class RefreshIn(BaseModel):
    refresh_token: str = Field(min_length=20, max_length=200)


class TokenOut(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int


# ------------------------------------------------------------------ me / profile


class MeOut(ORM):
    id: uuid.UUID
    email: str
    display_name: str | None
    locale: str
    timezone: str
    city_code: str | None
    notifications: dict
    created_at: datetime
    onboarding_completed: bool = False
    consents: dict[str, bool] = Field(default_factory=dict)


class MePatch(BaseModel):
    display_name: str | None = Field(default=None, max_length=80)
    city_code: str | None = Field(default=None, max_length=16)
    timezone: str | None = Field(default=None, max_length=64)
    notifications: dict[str, bool] | None = None


class StyleProfileIn(BaseModel):
    style_goals: list[str] = Tag
    preferred_style_tags: list[str] = Tag
    disliked_style_tags: list[str] = Tag
    preferred_fit: list[str] = Tag
    preferred_colors: list[str] = Tag
    avoided_colors: list[str] = Tag
    avoided_categories: list[str] = Tag
    comfort_requirements: list[str] = Tag
    lifestyle_context: str | None = Field(default=None, max_length=500)
    common_occasions: list[str] = Tag
    style_references: str | None = Field(default=None, max_length=500)
    fit_notes: str | None = Field(default=None, max_length=1000)
    budget_preferences: dict = Field(default_factory=dict)
    mark_onboarding_complete: bool = False

    @field_validator("preferred_fit")
    @classmethod
    def _fits(cls, v):
        return _check_all(v, FITS, "Caimento")

    @field_validator("preferred_colors", "avoided_colors")
    @classmethod
    def _colors(cls, v):
        return _check_all(v, COLORS, "Cor")

    @field_validator("common_occasions")
    @classmethod
    def _occ(cls, v):
        return _check_all(v, OCCASIONS, "Ocasião")

    @field_validator("style_goals", "preferred_style_tags", "disliked_style_tags", "avoided_categories", "comfort_requirements")
    @classmethod
    def _short_tags(cls, v):
        return [t.strip()[:40] for t in dict.fromkeys(v) if t.strip()]

    @field_validator("budget_preferences")
    @classmethod
    def _budget(cls, v: dict):
        allowed = {"min_brl", "max_brl", "prefers_second_hand"}
        if set(v) - allowed:
            raise ValueError("Campos de orçamento permitidos: min_brl, max_brl, prefers_second_hand")
        return v


class StyleProfileOut(StyleProfileIn, ORM):
    onboarding_completed_at: datetime | None = None
    updated_at: datetime | None = None


class MeasurementIn(BaseModel):
    key: str
    value: float = Field(gt=0, lt=400)
    unit: Literal["cm", "in", "kg"] = "cm"
    measured_at: date | None = None
    note: str | None = Field(default=None, max_length=200)

    @field_validator("key")
    @classmethod
    def _key(cls, v):
        if v not in MEASUREMENT_KEYS:
            raise ValueError("Medida desconhecida")
        return v


class MeasurementsIn(BaseModel):
    measurements: list[MeasurementIn] = Field(max_length=len(MEASUREMENT_KEYS))
    remove_keys: list[str] = Field(default_factory=list)


class MeasurementOut(BaseModel):
    key: str
    label: str
    value: float
    unit: str
    measured_at: date | None
    note: str | None


class BrandSizeRefIn(BaseModel):
    brand: str = Field(min_length=1, max_length=80)
    category: str = Field(min_length=1, max_length=40)
    size_label: str = Field(min_length=1, max_length=20)
    fit_note: str | None = Field(default=None, max_length=200)


class BrandSizeRefOut(BrandSizeRefIn, ORM):
    id: uuid.UUID


class ConsentIn(BaseModel):
    purpose: str
    granted: bool

    @field_validator("purpose")
    @classmethod
    def _p(cls, v):
        if v not in CONSENT_PURPOSES:
            raise ValueError("Finalidade desconhecida")
        return v


# ------------------------------------------------------------------ wardrobe


class WardrobeItemBase(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    category: str
    subcategory: str | None = Field(default=None, max_length=40)
    dominant_colors: list[str] = Field(default_factory=list, max_length=4)
    color_hex: list[str] = Field(default_factory=list, max_length=4)
    pattern: str | None = None
    material_estimate: str | None = Field(default=None, max_length=40)
    formality: int = Field(default=2, ge=1, le=5)
    warmth: int = Field(default=2, ge=1, le=5)
    fit: str | None = None
    style_tags: list[str] = Field(default_factory=list, max_length=10)
    season_tags: list[str] = Field(default_factory=list, max_length=3)
    brand: str | None = Field(default=None, max_length=80)
    size_label: str | None = Field(default=None, max_length=20)
    notes: str | None = Field(default=None, max_length=500)
    is_favorite: bool = False
    purchase_date: date | None = None

    @field_validator("category")
    @classmethod
    def _cat(cls, v):
        if v not in CATEGORIES:
            raise ValueError("Categoria inválida")
        return v

    @field_validator("dominant_colors")
    @classmethod
    def _colors(cls, v):
        return _check_all(v, COLORS, "Cor")

    @field_validator("color_hex")
    @classmethod
    def _hex(cls, v):
        import re

        for h in v:
            if not re.fullmatch(r"#[0-9A-Fa-f]{6}", h):
                raise ValueError("Cor hexadecimal inválida")
        return [h.upper() for h in v]

    @field_validator("pattern")
    @classmethod
    def _pattern(cls, v):
        if v is not None and v not in PATTERNS:
            raise ValueError("Estampa inválida")
        return v

    @field_validator("fit")
    @classmethod
    def _fit(cls, v):
        if v is not None and v not in FITS:
            raise ValueError("Caimento inválido")
        return v

    @field_validator("season_tags")
    @classmethod
    def _seasons(cls, v):
        return _check_all(v, SEASONS, "Estação")


class WardrobeItemCreate(WardrobeItemBase):
    upload_id: uuid.UUID | None = None  # from POST /wardrobe/analyze-image
    ai_suggestions_accepted: list[str] = Field(default_factory=list, max_length=10)


class WardrobeItemPatch(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
    category: str | None = None
    subcategory: str | None = Field(default=None, max_length=40)
    dominant_colors: list[str] | None = None
    color_hex: list[str] | None = None
    pattern: str | None = None
    material_estimate: str | None = Field(default=None, max_length=40)
    formality: int | None = Field(default=None, ge=1, le=5)
    warmth: int | None = Field(default=None, ge=1, le=5)
    fit: str | None = None
    style_tags: list[str] | None = None
    season_tags: list[str] | None = None
    brand: str | None = Field(default=None, max_length=80)
    size_label: str | None = Field(default=None, max_length=20)
    notes: str | None = Field(default=None, max_length=500)
    is_favorite: bool | None = None
    purchase_date: date | None = None
    laundry_status: str | None = None
    archived: bool | None = None

    @field_validator("category")
    @classmethod
    def _cat(cls, v):
        if v is not None and v not in CATEGORIES:
            raise ValueError("Categoria inválida")
        return v

    @field_validator("dominant_colors")
    @classmethod
    def _colors(cls, v):
        return v if v is None else _check_all(v, COLORS, "Cor")

    @field_validator("pattern")
    @classmethod
    def _pattern(cls, v):
        if v is not None and v not in PATTERNS:
            raise ValueError("Estampa inválida")
        return v

    @field_validator("fit")
    @classmethod
    def _fit(cls, v):
        if v is not None and v not in FITS:
            raise ValueError("Caimento inválido")
        return v

    @field_validator("season_tags")
    @classmethod
    def _seasons(cls, v):
        return v if v is None else _check_all(v, SEASONS, "Estação")

    @field_validator("laundry_status")
    @classmethod
    def _laundry(cls, v):
        if v is not None and v not in LAUNDRY_STATUSES:
            raise ValueError("Status de lavanderia inválido")
        return v


class ImageRefs(BaseModel):
    thumb_url: str | None = None
    image_url: str | None = None
    processed: bool = False


class WardrobeItemOut(ORM):
    id: uuid.UUID
    name: str
    category: str
    subcategory: str | None
    dominant_colors: list[str]
    color_hex: list[str]
    pattern: str | None
    material_estimate: str | None
    formality: int
    warmth: int
    fit: str | None
    style_tags: list[str]
    season_tags: list[str]
    brand: str | None
    size_label: str | None
    notes: str | None
    is_favorite: bool
    purchase_date: date | None
    last_worn_at: date | None
    wear_count: int
    laundry_status: str
    archived: bool
    image_processing_status: str
    ai_metadata: dict
    user_confirmed_metadata: bool
    images: ImageRefs = Field(default_factory=ImageRefs)
    created_at: datetime


class WardrobePage(BaseModel):
    items: list[WardrobeItemOut]
    total: int
    limit: int
    offset: int
    counts_by_category: dict[str, int]


class AnalyzeImageOut(BaseModel):
    upload_id: uuid.UUID
    thumb_url: str
    analysis: dict
    background_removed: bool
    retention: str


class MarkWornIn(BaseModel):
    worn_on: date | None = None


# ------------------------------------------------------------------ outfits


class LocationIn(BaseModel):
    city_code: str | None = None
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)


class RecommendIn(BaseModel):
    occasion: str = "casual"
    location: LocationIn | None = None
    exclude_outfit_ids: list[uuid.UUID] = Field(default_factory=list, max_length=20)
    required_item_id: uuid.UUID | None = None
    limit: int = Field(default=3, ge=1, le=5)
    for_date: date | None = None

    @field_validator("occasion")
    @classmethod
    def _occ(cls, v):
        if v not in OCCASIONS:
            raise ValueError("Ocasião inválida")
        return v


class OutfitItemOut(BaseModel):
    role: str
    role_label: str
    item: WardrobeItemOut


class OutfitOut(BaseModel):
    id: uuid.UUID
    title: str | None
    occasion: str | None
    occasion_label: str | None
    status: str
    source: str
    score: float | None
    signals: dict
    explanation: dict
    items: list[OutfitItemOut]
    missing_roles: list[str]
    weather: dict | None
    saved_at: datetime | None
    worn_on: date | None
    created_at: datetime


class RecommendOut(BaseModel):
    outfits: list[OutfitOut]
    weather: dict | None
    weather_status: Literal["ok", "unavailable", "not_configured", "no_location"]
    excluded_counts: dict[str, int]
    weights: dict[str, float]
    message: str | None = None


class OutfitCreateIn(BaseModel):
    title: str | None = Field(default=None, max_length=120)
    occasion: str | None = None
    items: list[dict] = Field(min_length=1, max_length=8)  # [{"wardrobe_item_id", "role"}]


class OutfitStatusIn(BaseModel):
    action: Literal["save", "reject", "wear", "unsave"]
    worn_on: date | None = None


class FeedbackIn(BaseModel):
    feedback_type: str
    wardrobe_item_id: uuid.UUID | None = None
    comment: str | None = Field(default=None, max_length=200)

    @field_validator("feedback_type")
    @classmethod
    def _t(cls, v):
        if v not in FEEDBACK_TYPES:
            raise ValueError("Tipo de feedback inválido")
        return v


class SwapIn(BaseModel):
    role: str
    replacement_item_id: uuid.UUID | None = None


class SwapOptionsOut(BaseModel):
    role: str
    options: list[dict]


# ------------------------------------------------------------------ stylist


class ChatIn(BaseModel):
    message: str = Field(min_length=1, max_length=1000)
    conversation_id: uuid.UUID | None = None
    location: LocationIn | None = None


class ChatMessageOut(ORM):
    id: uuid.UUID
    role: str
    content: str
    context_used: dict
    outfit_ids: list[uuid.UUID]
    generated_by: str | None
    created_at: datetime


class ChatOut(BaseModel):
    conversation_id: uuid.UUID
    reply: ChatMessageOut
    outfits: list[OutfitOut] = Field(default_factory=list)


class ConversationOut(ORM):
    id: uuid.UUID
    title: str | None
    created_at: datetime
    updated_at: datetime


# ------------------------------------------------------------------ sizing / color


class SizeRecommendIn(BaseModel):
    size_chart_id: uuid.UUID | None = None
    brand: str | None = Field(default=None, max_length=80)
    category: str | None = Field(default=None, max_length=40)
    line: str | None = Field(default=None, max_length=40)
    product_reference: str | None = Field(default=None, max_length=500)
    fit_preference: str | None = None

    @field_validator("fit_preference")
    @classmethod
    def _fit(cls, v):
        if v is not None and v not in FITS:
            raise ValueError("Caimento inválido")
        return v


class SizeChartOut(ORM):
    id: uuid.UUID
    brand: str
    country: str
    category: str
    line: str | None
    measurement_basis: str
    unit: str
    source_url: str | None
    source_type: str
    checked_at: date
    license_or_permission_note: str
    chart_data: dict
    status: str


class ColorCorrectionIn(BaseModel):
    direction: Literal["quente_claro", "quente_profundo", "frio_claro", "frio_profundo", "neutro_claro", "neutro_profundo"]


FEEDBACK_LABELS = FEEDBACK_TYPES
