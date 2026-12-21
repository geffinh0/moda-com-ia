"""Create a DEMO account with a synthetic wardrobe (flat silhouettes drawn here — no third-party
photos), a style profile, measurements and a fictitious size chart (status=demo).

    python -m scripts.seed_demo            # demo@exemplo.com / DemoStylist2026
Never run against production data; refuses when ENVIRONMENT=production.
"""

from __future__ import annotations

import io
import uuid
from datetime import UTC, date, datetime, timedelta
from decimal import Decimal

from PIL import Image, ImageDraw
from sqlalchemy import select

from app.config import get_settings
from app.db import session_factory, set_session_user
from app.domain import COLORS
from app.models import BodyMeasurement, MediaObject, SizeChart, StyleProfile, User, WardrobeItem
from app.providers.storage import build_storage
from app.services import auth, consent

EMAIL, PASSWORD = "demo@exemplo.com", "DemoStylist2026"

SHAPES = {
    "top": [(60, 40), (100, 25), (156, 25), (196, 40), (236, 95), (205, 118), (186, 96), (186, 230), (70, 230), (70, 96), (51, 118), (20, 95)],
    "outerwear": [(55, 35), (100, 20), (128, 60), (156, 20), (201, 35), (240, 230), (200, 236), (190, 120), (190, 236), (66, 236), (66, 120), (56, 236), (16, 230)],
    "bottom": [(70, 20), (186, 20), (200, 236), (140, 236), (128, 90), (116, 236), (56, 236)],
    "one_piece": [(92, 20), (164, 20), (172, 80), (150, 100), (210, 236), (46, 236), (106, 100), (84, 80)],
    "shoes": [(30, 150), (110, 140), (150, 110), (196, 120), (230, 160), (230, 190), (30, 190)],
    "bag": [(50, 100), (206, 100), (220, 230), (36, 230)],
}

WARDROBE = [
    ("Camiseta branca de algodão", "top", "camiseta", "branco", 1, 1, "regular", ["minimalista", "despojado"], 14),
    ("Camisa de linho azul-clara", "top", "camisa", "azul_claro", 3, 1, "solto", ["clássico"], 3),
    ("Blusa de seda vinho", "top", "blusa", "vinho", 4, 2, "regular", ["elegante"], 1),
    ("Tricô off-white", "top", "tricô", "off_white", 3, 4, "solto", ["minimalista"], 0),
    ("Regata preta canelada", "top", "regata", "preto", 1, 1, "ajustado", ["urbano"], 9),
    ("Calça de alfaiataria preta", "bottom", "calça", "preto", 4, 3, "regular", ["alfaiataria", "clássico"], 8),
    ("Jeans reto escuro", "bottom", "jeans", "jeans", 2, 3, "regular", ["despojado"], 20),
    ("Pantalona terracota", "bottom", "pantalona", "terracota", 3, 2, "solto", ["criativo", "boho"], 0),
    ("Saia midi caramelo", "bottom", "saia", "caramelo", 3, 2, "regular", ["romântico"], 2),
    ("Vestido midi verde-oliva", "one_piece", "vestido", "verde_oliva", 3, 2, "solto", ["boho"], 1),
    ("Blazer bege", "outerwear", "blazer", "bege", 4, 3, "regular", ["alfaiataria"], 4),
    ("Jaqueta jeans", "outerwear", "jaqueta", "jeans", 2, 3, "regular", ["despojado"], 3),
    ("Tênis branco de couro", "shoes", "tênis", "branco", 1, 2, None, ["urbano"], 25),
    ("Mocassim caramelo", "shoes", "mocassim", "caramelo", 4, 2, None, ["clássico"], 5),
    ("Sandália de tiras marrom", "shoes", "sandália", "marrom", 2, 1, None, ["boho"], 2),
    ("Bolsa tote preta", "bag", "tote", "preto", 3, 2, None, ["minimalista"], 10),
]

DEMO_CHART = {
    "key_measurements": ["busto", "cintura", "quadril"],
    "notes": "Tabela fictícia para demonstração — não corresponde a nenhuma marca real.",
    "sizes": [
        {"label": label, "measurements": {"busto": {"min": b, "max": b + 6}, "cintura": {"min": c, "max": c + 6}, "quadril": {"min": q, "max": q + 6}}}
        for label, b, c, q in [("PP", 78, 60, 86), ("P", 84, 66, 92), ("M", 90, 72, 98), ("G", 96, 78, 104), ("GG", 102, 84, 110),
                               ("G1", 108, 90, 116), ("G2", 114, 96, 122), ("G3", 120, 102, 128), ("G4", 126, 108, 134), ("G5", 132, 114, 140)]
    ],
}


def silhouette(category: str, hex_color: str) -> bytes:
    img = Image.new("RGB", (256, 256), (246, 242, 233))
    d = ImageDraw.Draw(img)
    rgb = tuple(int(hex_color[i:i + 2], 16) for i in (1, 3, 5))
    outline = tuple(max(0, c - 45) for c in rgb)
    shape = SHAPES.get(category, SHAPES["bag"])
    d.polygon(shape, fill=rgb, outline=outline)
    if category == "bag":
        d.arc((86, 40, 170, 150), 180, 360, fill=outline, width=8)
    buf = io.BytesIO()
    img.save(buf, "JPEG", quality=88)
    return buf.getvalue()


def main() -> None:
    s = get_settings()
    if s.environment == "production":
        raise SystemExit("Seed de demonstração não pode rodar em produção.")
    storage = build_storage(s)
    db = session_factory()()
    existing = db.scalar(select(User).where(User.email == EMAIL))
    if existing:
        print("Conta demo já existe.")
        return
    auth.register(db, EMAIL, PASSWORD, "Demo")
    user = db.scalar(select(User).where(User.email == EMAIL))
    set_session_user(db, user.id)
    user.city_code = "3550308"
    for purpose in ("garment_image_processing", "color_analysis", "ai_text_processing"):
        consent.set_consent(db, user.id, purpose, True)
    sp = db.scalar(select(StyleProfile).where(StyleProfile.user_id == user.id))
    sp.style_goals = ["usar mais o que já tenho", "vestir melhor no trabalho"]
    sp.preferred_style_tags = ["minimalista", "clássico", "boho"]
    sp.preferred_fit = ["regular", "solto"]
    sp.preferred_colors = ["terracota", "verde_oliva", "off_white"]
    sp.common_occasions = ["trabalho", "casual", "encontro"]
    sp.comfort_requirements = ["sem salto", "tecidos respiráveis"]
    sp.lifestyle_context = "Trabalho híbrido em São Paulo, deslocamento de metrô."
    sp.onboarding_completed_at = datetime.now(UTC)
    for key, value in {"altura": 168, "busto": 112, "cintura": 96, "quadril": 124}.items():
        db.add(BodyMeasurement(user_id=user.id, measurement_key=key, value=Decimal(value), unit="cm"))
    today = date.today()
    for idx, (name, cat, sub, color, formality, warmth, fit, tags, wears) in enumerate(WARDROBE):
        data = silhouette(cat, COLORS[color][1])
        key = f"u/{user.id}/{uuid.uuid4().hex}.jpg"
        storage.put(key, data, "image/jpeg")
        m = MediaObject(user_id=user.id, kind="garment_thumb", storage_key=key, content_type="image/jpeg", size_bytes=len(data),
                        width=256, height=256, provenance={"source": "demo_synthetic_silhouette"})
        db.add(m)
        db.flush()
        db.add(WardrobeItem(
            user_id=user.id, name=name, category=cat, subcategory=sub, dominant_colors=[color], color_hex=[COLORS[color][1]],
            pattern="liso", formality=formality, warmth=warmth, fit=fit, style_tags=tags, wear_count=wears,
            last_worn_at=(today - timedelta(days=(idx * 5) % 70 + 1)) if wears else None, image_thumb_id=m.id,
            image_original_id=m.id, image_processing_status="demo", ai_metadata={"demo": True},
            created_at=datetime.now(UTC) - timedelta(days=90 - idx)))
    db.commit()
    set_session_user(db, None)
    if not db.scalar(select(SizeChart).where(SizeChart.brand == "Marca Demonstração")):
        db.add(SizeChart(brand="Marca Demonstração", category="vestido", line="todas", measurement_basis="body", unit="cm",
                         source_url=None, source_type="demo", checked_at=today,
                         license_or_permission_note="Tabela fictícia criada para demonstração. Não é de nenhuma marca real.",
                         chart_data=DEMO_CHART, status="demo"))
        db.commit()
    print(f"Conta demo criada: {EMAIL} / {PASSWORD} ({len(WARDROBE)} peças sintéticas). Use DEMO_MODE=true para ver a tabela fictícia.")


if __name__ == "__main__":
    main()
