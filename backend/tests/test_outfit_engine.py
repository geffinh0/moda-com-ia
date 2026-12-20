import uuid
from datetime import date, timedelta

import pytest

from app.services.outfit_engine.engine import (
    Context,
    EngineWeights,
    FeedbackSignals,
    ItemView,
    NotEnoughItems,
    ProfileView,
    WeatherView,
    alternatives_for,
    color_signal,
    eligible,
    explain,
    generate,
    warmth_need,
)

TODAY = date(2026, 12, 20)


def item(name, category, **kw):
    return ItemView(id=uuid.uuid4(), name=name, category=category, **kw)


@pytest.fixture
def wardrobe():
    return [
        item("Camiseta branca", "top", subcategory="camiseta", colors=["branco"], formality=1, warmth=1, style_tags=["minimalista"]),
        item("Camisa social azul-clara", "top", subcategory="camisa", colors=["azul_claro"], formality=4, warmth=2, style_tags=["clássico"]),
        item("Tricô vinho", "top", subcategory="tricô", colors=["vinho"], formality=3, warmth=4),
        item("Jeans escuro", "bottom", subcategory="jeans", colors=["jeans"], formality=2, warmth=3),
        item("Calça de alfaiataria preta", "bottom", subcategory="calça", colors=["preto"], formality=4, warmth=3),
        item("Bermuda cáqui", "bottom", subcategory="bermuda", colors=["bege"], formality=1, warmth=1),
        item("Blazer cinza", "outerwear", subcategory="blazer", colors=["cinza"], formality=4, warmth=3),
        item("Tênis branco", "shoes", subcategory="tênis", colors=["branco"], formality=1, warmth=2),
        item("Mocassim caramelo", "shoes", subcategory="mocassim", colors=["caramelo"], formality=4, warmth=2),
        item("Sandália", "shoes", subcategory="sandália", colors=["marrom"], formality=1, warmth=1),
    ]


def test_excludes_unavailable_items(wardrobe):
    wardrobe[0].laundry_status = "dirty"
    wardrobe[1].archived = True
    ok, reasons = eligible(wardrobe, ProfileView(), Context(occasion="casual"), FeedbackSignals())
    names = {i.name for i in ok}
    assert "Camiseta branca" not in names and "Camisa social azul-clara" not in names
    assert reasons["para lavar ou lavando"] == 1 and reasons["arquivadas"] == 1


def test_work_occasion_prefers_formal_pieces(wardrobe):
    cands, _ = generate(wardrobe, ProfileView(), Context(occasion="trabalho", today=TODAY), limit=1)
    best = cands[0]
    assert best.items["bottom"].name == "Calça de alfaiataria preta"
    assert best.items["shoes"].name == "Mocassim caramelo"
    assert best.signals["occasion"] >= 0.9


def test_cold_weather_requires_layer_and_excludes_shorts(wardrobe):
    ctx = Context(occasion="trabalho", today=TODAY, weather=WeatherView(temperature_c=11, min_c=8, max_c=14))
    cands, reasons = generate(wardrobe, ProfileView(), ctx, limit=2)
    assert all("outerwear" in c.items for c in cands)
    assert all(c.items["bottom"].subcategory != "bermuda" for c in cands)
    assert reasons.get("frio demais para a peça", 0) >= 2  # bermuda + sandália


def test_hot_weather_drops_heavy_layers(wardrobe):
    ctx = Context(occasion="casual", today=TODAY, weather=WeatherView(temperature_c=33, min_c=26, max_c=35))
    cands, _ = generate(wardrobe, ProfileView(), ctx, limit=3)
    for c in cands:
        assert "outerwear" not in c.items
        assert c.items.get("top") is None or c.items["top"].name != "Tricô vinho"


def test_rain_penalizes_open_shoes(wardrobe):
    ctx = Context(occasion="casual", today=TODAY, weather=WeatherView(temperature_c=24, rainy=True))
    cands, _ = generate(wardrobe, ProfileView(), ctx, limit=1)
    assert cands[0].items["shoes"].subcategory != "sandália"


def test_missing_shoes_is_flagged_not_invented(wardrobe):
    no_shoes = [i for i in wardrobe if i.category != "shoes"]
    cands, _ = generate(no_shoes, ProfileView(), Context(today=TODAY), limit=1)
    assert "shoes" in cands[0].missing_roles
    assert "shoes" not in cands[0].items
    exp = explain(cands[0], {}, weather_available=False)
    assert exp["faltando"][0]["role"] == "shoes"
    assert exp["ajustado_ao_clima"] is False


def test_not_enough_items_raises():
    with pytest.raises(NotEnoughItems) as e:
        generate([item("Tênis", "shoes")], ProfileView(), Context())
    assert set(e.value.missing) == {"top", "bottom"}


def test_avoided_category_and_comfort_constraints(wardrobe):
    wardrobe.append(item("Scarpin", "shoes", subcategory="scarpin", formality=5))
    profile = ProfileView(avoided_categories=["bermuda"], comfort_requirements=["sem salto"])
    ok, _ = eligible(wardrobe, profile, Context(), FeedbackSignals())
    assert not any(i.subcategory in ("bermuda", "scarpin") for i in ok)


def test_color_harmony_rules():
    p = ProfileView()
    neutral = {"top": item("a", "top", colors=["branco"]), "bottom": item("b", "bottom", colors=["preto"])}
    accent = {"top": item("a", "top", colors=["vermelho"]), "bottom": item("b", "bottom", colors=["jeans"])}
    clash = {"top": item("a", "top", colors=["vermelho"]), "bottom": item("b", "bottom", colors=["verde"]),
             "shoes": item("c", "shoes", colors=["roxo"])}
    s_neutral, _ = color_signal(neutral, p)
    s_accent, _ = color_signal(accent, p)
    s_clash, note = color_signal(clash, p)
    assert s_accent > s_neutral > s_clash
    assert "Três ou mais" in note
    s_avoid, note = color_signal(accent, ProfileView(avoided_colors=["vermelho"]))
    assert s_avoid < s_accent and "evitar" in note


def test_two_patterns_penalized():
    p = ProfileView()
    a = {"top": item("a", "top", colors=["branco"], pattern="listrado"), "bottom": item("b", "bottom", colors=["preto"], pattern="xadrez")}
    b = {"top": item("a", "top", colors=["branco"], pattern="listrado"), "bottom": item("b", "bottom", colors=["preto"], pattern="liso")}
    assert color_signal(a, p)[0] < color_signal(b, p)[0]


def test_recently_worn_items_rank_lower(wardrobe):
    calca = next(i for i in wardrobe if i.name == "Calça de alfaiataria preta")
    calca.last_worn_at = TODAY - timedelta(days=1)
    cands, _ = generate(wardrobe, ProfileView(), Context(occasion="trabalho_casual", today=TODAY), limit=1)
    assert cands[0].items["bottom"].id != calca.id


def test_feedback_penalty_and_rejected_signature(wardrobe):
    cands, _ = generate(wardrobe, ProfileView(), Context(occasion="trabalho", today=TODAY), limit=1)
    first = cands[0]
    fb = FeedbackSignals(rejected_signatures={first.signature})
    again, _ = generate(wardrobe, ProfileView(), Context(occasion="trabalho", today=TODAY), fb=fb, limit=1)
    assert again[0].signature != first.signature


def test_regenerate_excludes_previous(wardrobe):
    ctx = Context(occasion="casual", today=TODAY)
    first, _ = generate(wardrobe, ProfileView(), ctx, limit=1)
    ctx.exclude_signatures = {first[0].signature}
    second, _ = generate(wardrobe, ProfileView(), ctx, limit=1)
    assert second[0].signature != first[0].signature


def test_required_item_is_used(wardrobe):
    tricô = next(i for i in wardrobe if i.name == "Tricô vinho")
    cands, _ = generate(wardrobe, ProfileView(), Context(occasion="casual", today=TODAY, required_item_id=tricô.id), limit=3)
    assert cands and all(c.items["top"].id == tricô.id for c in cands)


def test_swap_keeps_rest_and_ranks(wardrobe):
    ctx = Context(occasion="trabalho", today=TODAY)
    c = generate(wardrobe, ProfileView(), ctx, limit=1)[0][0]
    alts = alternatives_for(c, "shoes", wardrobe, ProfileView(), ctx)
    assert alts and all(a.category == "shoes" and a.id != c.items["shoes"].id for a, _ in alts)
    assert alts == sorted(alts, key=lambda x: -x[1])


def test_weights_are_configurable(wardrobe):
    ctx = Context(occasion="casual", today=TODAY)
    w = EngineWeights(occasion=0, weather=0, color=1, style=0, fit_comfort=0, recency=0, underused=0, practicality=0, feedback=0)
    c = generate(wardrobe, ProfileView(), ctx, weights=w, limit=1)[0][0]
    assert c.score == pytest.approx(c.signals["color"])


def test_warmth_need_offset_bounds():
    assert warmth_need(None) is None
    assert warmth_need(WeatherView(temperature_c=30)) == 1.0
    assert warmth_need(WeatherView(temperature_c=10), offset=2) == 5.0


def test_deterministic_output(wardrobe):
    ctx = Context(occasion="casual", today=TODAY)
    a = [c.signature for c in generate(wardrobe, ProfileView(), ctx)[0]]
    b = [c.signature for c in generate(wardrobe, ProfileView(), ctx)[0]]
    assert a == b
