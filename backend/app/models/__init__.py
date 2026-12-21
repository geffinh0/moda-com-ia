"""SQLAlchemy ORM models. Schema changes go through Alembic migrations (backend/migrations)."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from decimal import Decimal

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    Integer,
    Numeric,
    SmallInteger,
    String,
    Text,
    UniqueConstraint,
    func,
)
from sqlalchemy.dialects.postgresql import ARRAY, JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db import Base

TS = DateTime(timezone=True)


def _uuid() -> uuid.UUID:
    return uuid.uuid4()


def _now_col() -> Mapped[datetime]:
    return mapped_column(TS, server_default=func.now(), nullable=False)


def _user_fk() -> Mapped[uuid.UUID]:
    return mapped_column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), index=True, nullable=False)


class User(Base):
    __tablename__ = "users"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    email: Mapped[str] = mapped_column(String(320), unique=True, nullable=False)
    password_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    display_name: Mapped[str | None] = mapped_column(String(80))
    locale: Mapped[str] = mapped_column(String(10), default="pt-BR", nullable=False)
    timezone: Mapped[str] = mapped_column(String(64), default="America/Sao_Paulo", nullable=False)
    city_code: Mapped[str | None] = mapped_column(String(16))  # manual city (IBGE code), see data/br_cities.json
    notifications: Mapped[dict] = mapped_column(JSONB, default=dict, nullable=False)
    created_at: Mapped[datetime] = _now_col()
    updated_at: Mapped[datetime] = mapped_column(TS, server_default=func.now(), onupdate=func.now(), nullable=False)


class RefreshToken(Base):
    __tablename__ = "refresh_tokens"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    token_hash: Mapped[str] = mapped_column(String(128), unique=True, nullable=False)
    family_id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), nullable=False, index=True)
    expires_at: Mapped[datetime] = mapped_column(TS, nullable=False)
    revoked_at: Mapped[datetime | None] = mapped_column(TS)
    created_at: Mapped[datetime] = _now_col()


class Consent(Base):
    """Append-only consent ledger; the latest row per (user, purpose) is authoritative."""

    __tablename__ = "consents"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    purpose: Mapped[str] = mapped_column(String(40), nullable=False)
    version: Mapped[str] = mapped_column(String(20), nullable=False)
    granted: Mapped[bool] = mapped_column(Boolean, nullable=False)
    created_at: Mapped[datetime] = _now_col()


class AuditEvent(Base):
    """Privacy/account audit trail. user_id is nulled (not deleted) when an account is removed."""

    __tablename__ = "audit_events"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="SET NULL"), index=True
    )
    event_type: Mapped[str] = mapped_column(String(60), nullable=False)
    details: Mapped[dict] = mapped_column(JSONB, default=dict, nullable=False)
    created_at: Mapped[datetime] = _now_col()


class StyleProfile(Base):
    __tablename__ = "style_profiles"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), unique=True, nullable=False
    )
    style_goals: Mapped[list[str]] = mapped_column(ARRAY(String(40)), default=list, nullable=False)
    preferred_style_tags: Mapped[list[str]] = mapped_column(ARRAY(String(40)), default=list, nullable=False)
    disliked_style_tags: Mapped[list[str]] = mapped_column(ARRAY(String(40)), default=list, nullable=False)
    preferred_fit: Mapped[list[str]] = mapped_column(ARRAY(String(20)), default=list, nullable=False)
    preferred_colors: Mapped[list[str]] = mapped_column(ARRAY(String(30)), default=list, nullable=False)
    avoided_colors: Mapped[list[str]] = mapped_column(ARRAY(String(30)), default=list, nullable=False)
    avoided_categories: Mapped[list[str]] = mapped_column(ARRAY(String(40)), default=list, nullable=False)
    comfort_requirements: Mapped[list[str]] = mapped_column(ARRAY(String(60)), default=list, nullable=False)
    lifestyle_context: Mapped[str | None] = mapped_column(String(500))
    common_occasions: Mapped[list[str]] = mapped_column(ARRAY(String(30)), default=list, nullable=False)
    style_references: Mapped[str | None] = mapped_column(String(500))
    fit_notes: Mapped[str | None] = mapped_column(String(1000))
    budget_preferences: Mapped[dict] = mapped_column(JSONB, default=dict, nullable=False)
    onboarding_completed_at: Mapped[datetime | None] = mapped_column(TS)
    created_at: Mapped[datetime] = _now_col()
    updated_at: Mapped[datetime] = mapped_column(TS, server_default=func.now(), onupdate=func.now(), nullable=False)


class BodyMeasurement(Base):
    __tablename__ = "body_measurements"
    __table_args__ = (
        UniqueConstraint("user_id", "measurement_key"),
        CheckConstraint("value > 0 AND value < 400", name="ck_measurement_range"),
    )
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    measurement_key: Mapped[str] = mapped_column(String(30), nullable=False)
    value: Mapped[Decimal] = mapped_column(Numeric(6, 1), nullable=False)
    unit: Mapped[str] = mapped_column(String(4), nullable=False)  # stored normalized: cm or kg
    measured_at: Mapped[date | None] = mapped_column(Date)
    note: Mapped[str | None] = mapped_column(String(200))
    updated_at: Mapped[datetime] = mapped_column(TS, server_default=func.now(), onupdate=func.now(), nullable=False)


class BrandSizeReference(Base):
    """Sizes the user already wears in a brand ("na marca X uso M")."""

    __tablename__ = "brand_size_references"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    brand: Mapped[str] = mapped_column(String(80), nullable=False)
    category: Mapped[str] = mapped_column(String(40), nullable=False)
    size_label: Mapped[str] = mapped_column(String(20), nullable=False)
    fit_note: Mapped[str | None] = mapped_column(String(200))
    created_at: Mapped[datetime] = _now_col()


class MediaObject(Base):
    """Every stored file, so retention and deletion are traceable."""

    __tablename__ = "media_objects"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    kind: Mapped[str] = mapped_column(String(30), nullable=False)  # garment_original, garment_processed, garment_thumb
    storage_key: Mapped[str] = mapped_column(String(300), unique=True, nullable=False)
    content_type: Mapped[str] = mapped_column(String(50), nullable=False)
    size_bytes: Mapped[int] = mapped_column(Integer, nullable=False)
    width: Mapped[int | None] = mapped_column(Integer)
    height: Mapped[int | None] = mapped_column(Integer)
    provenance: Mapped[dict] = mapped_column(JSONB, default=dict, nullable=False)
    expires_at: Mapped[datetime | None] = mapped_column(TS)
    created_at: Mapped[datetime] = _now_col()


class WardrobeItem(Base):
    __tablename__ = "wardrobe_items"
    __table_args__ = (
        CheckConstraint("formality BETWEEN 1 AND 5", name="ck_item_formality"),
        CheckConstraint("warmth BETWEEN 1 AND 5", name="ck_item_warmth"),
        CheckConstraint("wear_count >= 0", name="ck_item_wear_count"),
        CheckConstraint("laundry_status IN ('clean','dirty','in_laundry')", name="ck_item_laundry"),
    )
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    name: Mapped[str] = mapped_column(String(120), nullable=False)
    category: Mapped[str] = mapped_column(String(20), nullable=False, index=True)
    subcategory: Mapped[str | None] = mapped_column(String(40))
    dominant_colors: Mapped[list[str]] = mapped_column(ARRAY(String(30)), default=list, nullable=False)
    color_hex: Mapped[list[str]] = mapped_column(ARRAY(String(7)), default=list, nullable=False)
    pattern: Mapped[str | None] = mapped_column(String(30))
    material_estimate: Mapped[str | None] = mapped_column(String(40))
    formality: Mapped[int] = mapped_column(SmallInteger, default=2, nullable=False)
    warmth: Mapped[int] = mapped_column(SmallInteger, default=2, nullable=False)
    fit: Mapped[str | None] = mapped_column(String(20))
    style_tags: Mapped[list[str]] = mapped_column(ARRAY(String(40)), default=list, nullable=False)
    season_tags: Mapped[list[str]] = mapped_column(ARRAY(String(20)), default=list, nullable=False)
    brand: Mapped[str | None] = mapped_column(String(80))
    size_label: Mapped[str | None] = mapped_column(String(20))
    notes: Mapped[str | None] = mapped_column(String(500))
    is_favorite: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    image_original_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("media_objects.id", ondelete="SET NULL")
    )
    image_processed_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("media_objects.id", ondelete="SET NULL")
    )
    image_thumb_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("media_objects.id", ondelete="SET NULL")
    )
    image_processing_status: Mapped[str] = mapped_column(String(20), default="none", nullable=False)
    ai_metadata: Mapped[dict] = mapped_column(JSONB, default=dict, nullable=False)
    user_confirmed_metadata: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    purchase_date: Mapped[date | None] = mapped_column(Date)
    last_worn_at: Mapped[date | None] = mapped_column(Date)
    wear_count: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    laundry_status: Mapped[str] = mapped_column(String(12), default="clean", nullable=False)
    archived_at: Mapped[datetime | None] = mapped_column(TS)
    created_at: Mapped[datetime] = _now_col()
    updated_at: Mapped[datetime] = mapped_column(TS, server_default=func.now(), onupdate=func.now(), nullable=False)

    @property
    def archived(self) -> bool:
        return self.archived_at is not None


class WearEvent(Base):
    __tablename__ = "wear_events"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    wardrobe_item_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("wardrobe_items.id", ondelete="CASCADE"), index=True, nullable=False
    )
    outfit_id: Mapped[uuid.UUID | None] = mapped_column(UUID(as_uuid=True), ForeignKey("outfits.id", ondelete="SET NULL"))
    worn_on: Mapped[date] = mapped_column(Date, nullable=False)
    created_at: Mapped[datetime] = _now_col()


class Outfit(Base):
    __tablename__ = "outfits"
    __table_args__ = (
        CheckConstraint("status IN ('suggested','saved','rejected','worn')", name="ck_outfit_status"),
    )
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    title: Mapped[str | None] = mapped_column(String(120))
    occasion: Mapped[str | None] = mapped_column(String(30))
    weather_context: Mapped[dict | None] = mapped_column(JSONB)
    recommendation_reason: Mapped[dict] = mapped_column(JSONB, default=dict, nullable=False)
    score_breakdown: Mapped[dict] = mapped_column(JSONB, default=dict, nullable=False)
    missing_roles: Mapped[list[str]] = mapped_column(ARRAY(String(20)), default=list, nullable=False)
    source: Mapped[str] = mapped_column(String(20), default="engine", nullable=False)
    status: Mapped[str] = mapped_column(String(12), default="suggested", nullable=False)
    saved_at: Mapped[datetime | None] = mapped_column(TS)
    worn_on: Mapped[date | None] = mapped_column(Date)
    created_at: Mapped[datetime] = _now_col()

    items: Mapped[list["OutfitItem"]] = relationship(
        back_populates="outfit", cascade="all, delete-orphan", order_by="OutfitItem.sort_order"
    )


class OutfitItem(Base):
    __tablename__ = "outfit_items"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    outfit_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("outfits.id", ondelete="CASCADE"), index=True, nullable=False
    )
    wardrobe_item_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("wardrobe_items.id", ondelete="CASCADE"), nullable=False
    )
    role: Mapped[str] = mapped_column(String(20), nullable=False)
    sort_order: Mapped[int] = mapped_column(SmallInteger, default=0, nullable=False)

    outfit: Mapped[Outfit] = relationship(back_populates="items")
    item: Mapped[WardrobeItem] = relationship(lazy="joined")


class OutfitFeedback(Base):
    __tablename__ = "outfit_feedback"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    outfit_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("outfits.id", ondelete="CASCADE"), index=True, nullable=False
    )
    wardrobe_item_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("wardrobe_items.id", ondelete="CASCADE")
    )
    feedback_type: Mapped[str] = mapped_column(String(30), nullable=False)
    feedback_value: Mapped[str | None] = mapped_column(String(200))
    occasion: Mapped[str | None] = mapped_column(String(30))
    created_at: Mapped[datetime] = _now_col()


class ColorProfile(Base):
    __tablename__ = "color_profiles"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    result_label: Mapped[str] = mapped_column(String(60), nullable=False)
    palette_data: Mapped[dict] = mapped_column(JSONB, nullable=False)
    measurements: Mapped[dict] = mapped_column(JSONB, default=dict, nullable=False)
    confidence: Mapped[str] = mapped_column(String(10), nullable=False)
    limitations: Mapped[list[str]] = mapped_column(ARRAY(Text), default=list, nullable=False)
    processing_provider: Mapped[str] = mapped_column(String(40), nullable=False)
    consent_id: Mapped[uuid.UUID | None] = mapped_column(UUID(as_uuid=True), ForeignKey("consents.id", ondelete="SET NULL"))
    user_corrected: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    created_at: Mapped[datetime] = _now_col()
    updated_at: Mapped[datetime] = mapped_column(TS, server_default=func.now(), onupdate=func.now(), nullable=False)


class SizeChart(Base):
    """Brand size chart with provenance. Never invent one: see docs/AI_PIPELINE.md#tamanhos."""

    __tablename__ = "size_charts"
    __table_args__ = (
        CheckConstraint("status IN ('active','stale','demo','retired')", name="ck_chart_status"),
        CheckConstraint(
            "source_type IN ('official_site','brand_provided','partner_feed','manual_curated','demo')",
            name="ck_chart_source_type",
        ),
    )
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    brand: Mapped[str] = mapped_column(String(80), nullable=False, index=True)
    country: Mapped[str] = mapped_column(String(2), default="BR", nullable=False)
    category: Mapped[str] = mapped_column(String(40), nullable=False)
    line: Mapped[str | None] = mapped_column(String(40))  # e.g. "feminino", "masculino", "plus", "unissex"
    measurement_basis: Mapped[str] = mapped_column(String(10), nullable=False)  # body | garment
    unit: Mapped[str] = mapped_column(String(4), default="cm", nullable=False)
    source_url: Mapped[str | None] = mapped_column(String(500))
    source_type: Mapped[str] = mapped_column(String(20), nullable=False)
    checked_at: Mapped[date] = mapped_column(Date, nullable=False)
    license_or_permission_note: Mapped[str] = mapped_column(String(500), nullable=False)
    chart_data: Mapped[dict] = mapped_column(JSONB, nullable=False)
    status: Mapped[str] = mapped_column(String(10), default="active", nullable=False)
    created_at: Mapped[datetime] = _now_col()


class SizeRecommendation(Base):
    __tablename__ = "size_recommendations"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    size_chart_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("size_charts.id", ondelete="SET NULL")
    )
    product_reference: Mapped[str | None] = mapped_column(String(500))
    input_measurements_snapshot: Mapped[dict] = mapped_column(JSONB, nullable=False)
    suggested_size: Mapped[str | None] = mapped_column(String(20))
    explanation: Mapped[dict] = mapped_column(JSONB, nullable=False)
    confidence: Mapped[str] = mapped_column(String(10), nullable=False)
    created_at: Mapped[datetime] = _now_col()


class StylistConversation(Base):
    __tablename__ = "stylist_conversations"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    title: Mapped[str | None] = mapped_column(String(120))
    created_at: Mapped[datetime] = _now_col()
    updated_at: Mapped[datetime] = mapped_column(TS, server_default=func.now(), onupdate=func.now(), nullable=False)
    messages: Mapped[list["StylistMessage"]] = relationship(
        back_populates="conversation", cascade="all, delete-orphan", order_by="StylistMessage.created_at"
    )


class StylistMessage(Base):
    __tablename__ = "stylist_messages"
    __table_args__ = (CheckConstraint("role IN ('user','assistant')", name="ck_msg_role"),)
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = _user_fk()
    conversation_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("stylist_conversations.id", ondelete="CASCADE"), index=True, nullable=False
    )
    role: Mapped[str] = mapped_column(String(10), nullable=False)
    content: Mapped[str] = mapped_column(Text, nullable=False)
    context_used: Mapped[dict] = mapped_column(JSONB, default=dict, nullable=False)
    outfit_ids: Mapped[list[uuid.UUID]] = mapped_column(ARRAY(UUID(as_uuid=True)), default=list, nullable=False)
    generated_by: Mapped[str | None] = mapped_column(String(40))
    created_at: Mapped[datetime] = mapped_column(TS, server_default=func.clock_timestamp(), nullable=False)
    conversation: Mapped[StylistConversation] = relationship(back_populates="messages")


class AIInteraction(Base):
    """Operational metadata only — never raw prompts, photos or measurements."""

    __tablename__ = "ai_interactions"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), index=True
    )
    task_type: Mapped[str] = mapped_column(String(40), nullable=False)
    provider: Mapped[str] = mapped_column(String(40), nullable=False)
    model: Mapped[str | None] = mapped_column(String(80))
    latency_ms: Mapped[int | None] = mapped_column(Integer)
    status: Mapped[str] = mapped_column(String(20), nullable=False)
    token_usage: Mapped[dict | None] = mapped_column(JSONB)
    created_at: Mapped[datetime] = _now_col()


# Tables protected by row-level security (owner = user_id). Used by the migration and tests.
RLS_TABLES = [
    "consents",
    "style_profiles",
    "body_measurements",
    "brand_size_references",
    "media_objects",
    "wardrobe_items",
    "wear_events",
    "outfits",
    "outfit_items",
    "outfit_feedback",
    "color_profiles",
    "size_recommendations",
    "stylist_conversations",
    "stylist_messages",
    "ai_interactions",
]
# refresh_tokens is deliberately NOT under RLS: it is looked up by token hash before the
# user is known. It is only touched by app/services/auth.py.
