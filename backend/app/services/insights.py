"""Deterministic wardrobe insights: counts, underused pieces and practical gaps.
Gaps are phrased as *types* of pieces — never products, brands or prices."""

from __future__ import annotations

import uuid
from datetime import date, timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.domain import CATEGORIES, COLORS, OCCASIONS
from app.models import StyleProfile, WardrobeItem


def wardrobe_insights(db: Session, user_id: uuid.UUID, today: date | None = None) -> dict:
    today = today or date.today()
    items = [i for i in db.scalars(select(WardrobeItem).where(WardrobeItem.user_id == user_id)).all() if i.archived_at is None]
    sp = db.scalar(select(StyleProfile).where(StyleProfile.user_id == user_id))
    by_cat: dict[str, list[WardrobeItem]] = {c: [] for c in CATEGORIES}
    for i in items:
        by_cat.setdefault(i.category, []).append(i)
    counts = {c: len(v) for c, v in by_cat.items()}
    cutoff = today - timedelta(days=60)
    underused = sorted(
        [i for i in items if (i.last_worn_at is None or i.last_worn_at < cutoff) and (today - i.created_at.date()).days >= 14],
        key=lambda i: (i.wear_count, i.last_worn_at or date.min),
    )[:6]
    unavailable = [i for i in items if i.laundry_status != "clean"]
    gaps: list[dict] = []

    def gap(key: str, title: str, why: str, priority: int) -> None:
        gaps.append({"key": key, "title": title, "why": why, "priority": priority})

    if counts["shoes"] == 0:
        gap("shoes", "Um calçado versátil", "Sem calçados cadastrados, nenhum look fica completo.", 1)
    if counts["top"] + counts["one_piece"] == 0 or counts["bottom"] + counts["one_piece"] == 0:
        gap("base", "Peças-base (parte de cima e de baixo)", "São necessárias para montar qualquer combinação.", 1)
    if counts["outerwear"] == 0:
        gap("outerwear", "Uma camada leve (cardigã, jaqueta ou blazer)",
            "Ajuda em dias frios, ambientes com ar-condicionado e mudanças de temperatura.", 2)
    neutral_bottoms = [i for i in by_cat["bottom"] if i.dominant_colors and COLORS.get(i.dominant_colors[0], ("", "", ""))[2] == "neutral"]
    if by_cat["bottom"] and not neutral_bottoms:
        gap("neutral_bottom", "Uma parte de baixo neutra",
            "Neutros (preto, jeans, bege, marinho) combinam com mais partes de cima que você já tem.", 2)
    occasions = list(sp.common_occasions) if sp else []
    for occ in occasions:
        lo, hi = OCCASIONS[occ]["formality"]
        core = [i for i in items if i.category in ("top", "bottom", "one_piece") and lo - 1 <= i.formality <= hi + 1]
        if len(core) < 2:
            gap(f"occasion_{occ}", f"Opções para {OCCASIONS[occ]['label'].lower()}",
                "Você indicou essa ocasião como frequente, mas há poucas peças na formalidade adequada.", 2)
    patterned = [i for i in items if i.pattern and i.pattern not in ("liso", "texturizado")]
    if items and len(patterned) / len(items) > 0.6:
        gap("plain", "Mais peças lisas", "Muitas estampas dificultam combinar; peças lisas equilibram.", 3)
    gaps.sort(key=lambda g: g["priority"])
    total = len(items)
    combos = counts["top"] * counts["bottom"] * max(1, counts["shoes"]) + counts["one_piece"] * max(1, counts["shoes"])
    return {
        "total_items": total,
        "counts_by_category": counts,
        "approx_combinations": combos,
        "underused": [{"id": str(i.id), "name": i.name, "wear_count": i.wear_count,
                       "last_worn_at": i.last_worn_at.isoformat() if i.last_worn_at else None} for i in underused],
        "unavailable_count": len(unavailable),
        "gaps": gaps,
        "note": "Sugestões por tipo de peça, com base no que você já tem — não são anúncios.",
    }
