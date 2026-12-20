"""Transparent outfit recommendation engine (docs/AI_PIPELINE.md#motor-de-looks).

Pipeline: eligible items -> hard constraints -> candidate combinations (bounded) ->
weighted signals -> diversified ranking -> deterministic pt-BR explanation.
Pure functions over plain dataclasses: no database, no network, fully unit-testable.
The scores are heuristics to *rank* the user's own options, not fashion truth.
"""

from __future__ import annotations

import itertools
import statistics
import uuid
from dataclasses import dataclass, field
from datetime import date

from app.domain import COLORS, FAMILY_HUE, OCCASIONS, OPEN_SHOES, WARM_ONLY_SUBCATEGORIES

# ---------------------------------------------------------------- data types


@dataclass
class ItemView:
    id: uuid.UUID
    name: str
    category: str
    subcategory: str | None = None
    colors: list[str] = field(default_factory=list)
    pattern: str | None = None
    formality: int = 2
    warmth: int = 2
    fit: str | None = None
    style_tags: list[str] = field(default_factory=list)
    is_favorite: bool = False
    wear_count: int = 0
    last_worn_at: date | None = None
    laundry_status: str = "clean"
    archived: bool = False
    age_days: int = 30


@dataclass
class ProfileView:
    preferred_style_tags: list[str] = field(default_factory=list)
    disliked_style_tags: list[str] = field(default_factory=list)
    preferred_fit: list[str] = field(default_factory=list)
    preferred_colors: list[str] = field(default_factory=list)
    avoided_colors: list[str] = field(default_factory=list)
    avoided_categories: list[str] = field(default_factory=list)  # subcategory keys too
    comfort_requirements: list[str] = field(default_factory=list)
    palette_colors: list[str] = field(default_factory=list)  # from a saved color profile


@dataclass
class WeatherView:
    temperature_c: float
    min_c: float | None = None
    max_c: float | None = None
    rainy: bool = False


@dataclass
class FeedbackSignals:
    """Derived from outfit_feedback; never rewrites explicit preferences."""

    item_penalty: dict[uuid.UUID, float] = field(default_factory=dict)  # 0..1
    formality_offset: float = 0.0  # +: user found looks too casual -> aim higher
    warmth_offset: float = 0.0  # +: user felt cold -> aim warmer
    rejected_signatures: set[frozenset] = field(default_factory=set)


@dataclass
class EngineWeights:
    occasion: float = 0.24
    weather: float = 0.20
    color: float = 0.18
    style: float = 0.10
    fit_comfort: float = 0.07
    recency: float = 0.08
    underused: float = 0.05
    practicality: float = 0.04
    feedback: float = 0.04

    def as_dict(self) -> dict[str, float]:
        return dict(self.__dict__)


@dataclass
class Context:
    occasion: str = "casual"
    today: date = field(default_factory=date.today)
    weather: WeatherView | None = None
    exclude_signatures: set[frozenset] = field(default_factory=set)
    required_item_id: uuid.UUID | None = None  # "monte um look com esta peça"


@dataclass
class Candidate:
    items: dict[str, ItemView]  # role -> item
    score: float = 0.0
    signals: dict[str, float] = field(default_factory=dict)
    notes: dict[str, str] = field(default_factory=dict)
    missing_roles: list[str] = field(default_factory=list)

    @property
    def signature(self) -> frozenset:
        return frozenset(i.id for i in self.items.values())


@dataclass
class Recommendation:
    candidate: Candidate
    explanation: dict
    alternatives: dict[str, list[ItemView]]


class NotEnoughItems(Exception):
    def __init__(self, missing: list[str]):
        super().__init__("Peças insuficientes")
        self.missing = missing


# ---------------------------------------------------------------- weather helpers

CORE_ROLES = ("top", "bottom", "one_piece", "outerwear", "shoes")


def warmth_need(w: WeatherView | None, offset: float = 0.0) -> float | None:
    if w is None:
        return None
    t = w.temperature_c
    if w.max_c is not None and w.min_c is not None:
        t = (w.temperature_c * 2 + w.max_c + w.min_c) / 4  # the day, weighted toward now
    if t >= 28:
        need = 1.0
    elif t >= 23:
        need = 1.6
    elif t >= 18:
        need = 2.5
    elif t >= 13:
        need = 3.4
    else:
        need = 4.4
    return max(1.0, min(5.0, need + offset))


def outfit_warmth(items: dict[str, ItemView]) -> float:
    if "one_piece" in items:
        core = items["one_piece"].warmth
    else:
        core = statistics.mean([items[r].warmth for r in ("top", "bottom") if r in items] or [2])
    if "outerwear" in items:
        core = core + 0.6 * items["outerwear"].warmth
    return min(5.0, core)


# ---------------------------------------------------------------- hard constraints


def _formality_range(occasion: str, offset: float) -> tuple[float, float]:
    lo, hi = OCCASIONS.get(occasion, OCCASIONS["casual"])["formality"]
    return lo + offset, hi + offset


def eligible(items: list[ItemView], profile: ProfileView, ctx: Context, fb: FeedbackSignals) -> tuple[list[ItemView], dict[str, int]]:
    """Returns eligible items and counts of exclusions by reason (for honest messaging)."""
    reasons: dict[str, int] = {}

    def drop(reason: str) -> bool:
        reasons[reason] = reasons.get(reason, 0) + 1
        return False

    lo, hi = _formality_range(ctx.occasion, fb.formality_offset)
    temp = ctx.weather.temperature_c if ctx.weather else None
    no_heels = "sem salto" in profile.comfort_requirements
    no_tight = "sem peças muito justas" in profile.comfort_requirements

    def ok(i: ItemView) -> bool:
        if i.archived:
            return drop("arquivadas")
        if i.laundry_status != "clean":
            return drop("para lavar ou lavando")
        if i.category in profile.avoided_categories or (i.subcategory and i.subcategory in profile.avoided_categories):
            return drop("categorias que você evita")
        if no_heels and i.subcategory == "scarpin":
            return drop("conforto (sem salto)")
        if no_tight and i.fit == "justo":
            return drop("conforto (sem peças justas)")
        if i.category in CORE_ROLES and (i.formality < lo - 2 or i.formality > hi + 2):
            return drop("formalidade muito distante da ocasião")
        if temp is not None and i.category in CORE_ROLES:
            if temp < 16 and i.subcategory in WARM_ONLY_SUBCATEGORIES:
                return drop("frio demais para a peça")
            if temp >= 29 and i.warmth >= 4:
                return drop("quente demais para a peça")
            if temp >= 26 and i.category == "outerwear" and i.warmth >= 3:
                return drop("quente demais para a peça")
        return True

    out = [i for i in items if ok(i)]
    return out, reasons


# ---------------------------------------------------------------- signals


def _primary_color(i: ItemView) -> str | None:
    return i.colors[0] if i.colors else None


def _family(color: str | None) -> str | None:
    return COLORS[color][2] if color in COLORS else None


def color_signal(items: dict[str, ItemView], profile: ProfileView) -> tuple[float, str]:
    main = [items[r] for r in CORE_ROLES if r in items]
    colors = [_primary_color(i) for i in main if _primary_color(i)]
    if not colors:
        return 0.6, "Cores não informadas; não avaliei a combinação de cores."
    fams = {f for f in (_family(c) for c in colors) if f and f not in ("neutral", "metallic")}
    if len(fams) == 0:
        score, note = 0.82, "Base neutra, fácil de combinar e de ajustar com um acessório."
    elif len(fams) == 1:
        score, note = 1.0, "Uma cor de destaque sobre neutros: equilíbrio sem esforço."
    elif len(fams) == 2:
        a, b = (FAMILY_HUE.get(f, 0) for f in fams)
        diff = min(abs(a - b), 360 - abs(a - b))
        if diff <= 60:
            score, note = 0.86, "Cores vizinhas (análogas) criam um look harmonioso."
        elif 140 <= diff <= 220:
            score, note = 0.74, "Cores complementares geram contraste marcante."
        else:
            score, note = 0.5, "Duas cores fortes sem relação clara; pode ficar chamativo."
    else:
        score, note = 0.3, "Três ou mais cores fortes disputam atenção."
    patterned = [i for i in main if i.pattern and i.pattern not in ("liso", "texturizado")]
    if len(patterned) > 1:
        score -= 0.25
        note += " Há mais de uma estampa; considere trocar uma por peça lisa."
    avoided = [c for c in colors if c in profile.avoided_colors]
    if avoided:
        score -= 0.35
        note += f" Inclui {COLORS[avoided[0]][0].lower()}, cor que você prefere evitar."
    liked = set(profile.preferred_colors) | set(profile.palette_colors)
    if liked and any(c in liked for c in colors):
        score += 0.1
        note += " Usa cores da sua preferência/paleta."
    return max(0.0, min(1.0, score)), note


def occasion_signal(items: dict[str, ItemView], occasion: str, offset: float) -> tuple[float, str]:
    lo, hi = _formality_range(occasion, offset)
    vals = []
    for r in CORE_ROLES:
        if r in items:
            f = items[r].formality
            dist = 0 if lo <= f <= hi else min(abs(f - lo), abs(f - hi))
            vals.append(max(0.0, 1 - dist / 2))
    score = statistics.mean(vals) if vals else 0.5
    label = OCCASIONS.get(occasion, OCCASIONS["casual"])["label"].lower()
    if score >= 0.9:
        note = f"Formalidade alinhada a {label}."
    elif score >= 0.6:
        note = f"Formalidade próxima do ideal para {label}; uma peça destoa um pouco."
    else:
        note = f"Formalidade abaixo/acima do esperado para {label}: foi o melhor possível com as peças disponíveis."
    return score, note


def weather_signal(items: dict[str, ItemView], ctx: Context, fb: FeedbackSignals) -> tuple[float, str]:
    need = warmth_need(ctx.weather, fb.warmth_offset)
    if need is None:
        return 0.6, "Sem dados de clima: este look não foi ajustado à temperatura."
    have = outfit_warmth(items)
    score = max(0.0, 1 - abs(have - need) / 2.5)
    t = round(ctx.weather.temperature_c)
    if score >= 0.8:
        note = f"Nível de aquecimento adequado para cerca de {t} °C."
    elif have < need:
        note = f"Pode ficar leve demais para {t} °C; leve uma camada extra."
    else:
        note = f"Pode esquentar com {t} °C; prefira tecidos leves ou dispense a camada."
    return score, note


def style_signal(items: dict[str, ItemView], profile: ProfileView) -> float:
    if not profile.preferred_style_tags and not profile.disliked_style_tags:
        return 0.6
    pts = []
    for i in items.values():
        tags = set(i.style_tags)
        p = 0.5 + 0.5 * bool(tags & set(profile.preferred_style_tags)) - 0.5 * bool(tags & set(profile.disliked_style_tags))
        pts.append(p)
    return max(0.0, min(1.0, statistics.mean(pts)))


def fit_signal(items: dict[str, ItemView], profile: ProfileView) -> float:
    if not profile.preferred_fit:
        return 0.6
    vals = [1.0 if i.fit in profile.preferred_fit else (0.5 if i.fit is None else 0.3) for i in items.values() if i.category != "accessory"]
    return statistics.mean(vals) if vals else 0.6


def recency_signal(items: dict[str, ItemView], today: date) -> tuple[float, list[ItemView]]:
    vals, recent = [], []
    for i in items.values():
        if i.last_worn_at is None:
            vals.append(1.0)
            continue
        days = (today - i.last_worn_at).days
        vals.append(min(1.0, max(0.0, days / 7)))
        if days <= 2:
            recent.append(i)
    return statistics.mean(vals) if vals else 1.0, recent


def underused_signal(items: dict[str, ItemView], median_wear: float, today: date) -> tuple[float, list[ItemView]]:
    under = [i for i in items.values() if i.age_days >= 14 and i.wear_count <= max(1, median_wear * 0.5)
             and (i.last_worn_at is None or (today - i.last_worn_at).days >= 30)]
    return (1.0 if under else 0.5), under


def practicality_signal(items: dict[str, ItemView], ctx: Context) -> tuple[float, str | None]:
    if ctx.weather and ctx.weather.rainy:
        shoes = items.get("shoes")
        if shoes and shoes.subcategory in OPEN_SHOES:
            return 0.2, "Previsão de chuva: um calçado fechado seria mais prático."
        if "outerwear" not in items:
            return 0.6, "Previsão de chuva: considere levar uma camada ou guarda-chuva."
        return 1.0, None
    return 0.8, None


# ---------------------------------------------------------------- generation & ranking


def _score(c: Candidate, profile: ProfileView, ctx: Context, fb: FeedbackSignals, w: EngineWeights, median_wear: float) -> None:
    s_occ, n_occ = occasion_signal(c.items, ctx.occasion, fb.formality_offset)
    s_wea, n_wea = weather_signal(c.items, ctx, fb)
    s_col, n_col = color_signal(c.items, profile)
    s_sty = style_signal(c.items, profile)
    s_fit = fit_signal(c.items, profile)
    s_rec, recent = recency_signal(c.items, ctx.today)
    s_und, under = underused_signal(c.items, median_wear, ctx.today)
    s_pra, n_pra = practicality_signal(c.items, ctx)
    pen = [fb.item_penalty.get(i.id, 0.0) for i in c.items.values()]
    s_fb = 1 - max(pen) if pen else 1.0
    c.signals = {
        "occasion": round(s_occ, 3), "weather": round(s_wea, 3), "color": round(s_col, 3), "style": round(s_sty, 3),
        "fit_comfort": round(s_fit, 3), "recency": round(s_rec, 3), "underused": round(s_und, 3),
        "practicality": round(s_pra, 3), "feedback": round(s_fb, 3),
    }
    c.score = round(sum(getattr(w, k) * v for k, v in c.signals.items()) / sum(w.as_dict().values()), 4)
    c.notes = {"occasion": n_occ, "weather": n_wea, "color": n_col}
    if n_pra:
        c.notes["practicality"] = n_pra
    if recent:
        c.notes["recency"] = f"{recent[0].name} foi usada há poucos dias."
    if under:
        c.notes["underused"] = f"Dá uma nova chance para {under[0].name}, pouco usada ultimamente."


def _prescore(i: ItemView, profile: ProfileView, ctx: Context, fb: FeedbackSignals) -> float:
    lo, hi = _formality_range(ctx.occasion, fb.formality_offset)
    dist = 0 if lo <= i.formality <= hi else min(abs(i.formality - lo), abs(i.formality - hi))
    s = 1 - dist / 3
    need = warmth_need(ctx.weather, fb.warmth_offset)
    if need is not None and i.category in ("top", "bottom", "one_piece"):
        s += 0.5 * (1 - abs(i.warmth - need) / 4)
    if set(i.style_tags) & set(profile.preferred_style_tags):
        s += 0.2
    if i.last_worn_at and (ctx.today - i.last_worn_at).days <= 2:
        s -= 0.3
    s -= fb.item_penalty.get(i.id, 0.0)
    return s


POOL_LIMIT = 6


def generate(items: list[ItemView], profile: ProfileView, ctx: Context, fb: FeedbackSignals | None = None,
             weights: EngineWeights | None = None, limit: int = 3) -> tuple[list[Candidate], dict[str, int]]:
    fb = fb or FeedbackSignals()
    w = weights or EngineWeights()
    pool_all, excluded = eligible(items, profile, ctx, fb)
    by: dict[str, list[ItemView]] = {}
    for i in pool_all:
        by.setdefault(i.category, []).append(i)
    if ctx.weather and ctx.weather.rainy:
        closed = [s for s in by.get("shoes", []) if s.subcategory not in OPEN_SHOES]
        if closed and len(closed) < len(by["shoes"]):
            excluded["calçado aberto em dia de chuva"] = len(by["shoes"]) - len(closed)
            by["shoes"] = closed
    required = next((i for i in pool_all if i.id == ctx.required_item_id), None) if ctx.required_item_id else None
    for cat, lst in by.items():
        lst.sort(key=lambda i: _prescore(i, profile, ctx, fb), reverse=True)
        top = lst[:POOL_LIMIT]
        if required and required.category == cat and required not in top:
            top = [required] + top[: POOL_LIMIT - 1]
        if required and required.category == cat:
            top = [required]
        by[cat] = top

    has_two_piece = bool(by.get("top")) and bool(by.get("bottom"))
    has_one_piece = bool(by.get("one_piece"))
    if not has_two_piece and not has_one_piece:
        missing = []
        if not by.get("top") and not by.get("one_piece"):
            missing.append("top")
        if not by.get("bottom") and not by.get("one_piece"):
            missing.append("bottom")
        raise NotEnoughItems(missing)

    need = warmth_need(ctx.weather, fb.warmth_offset)
    temp = ctx.weather.temperature_c if ctx.weather else None
    outer_options: list[ItemView | None]
    if temp is not None and temp >= 26:
        outer_options = [None]
    elif need is not None and need >= 3.0:
        outer_options = list(by.get("outerwear", [])[:3]) or [None]
    else:
        outer_options = [None] + list(by.get("outerwear", [])[:2])
    shoe_options: list[ItemView | None] = list(by.get("shoes", [])) or [None]

    bases: list[dict[str, ItemView]] = []
    if has_two_piece:
        bases += [{"top": t, "bottom": b} for t, b in itertools.product(by["top"], by["bottom"])]
    if has_one_piece:
        bases += [{"one_piece": o} for o in by["one_piece"]]

    cands: list[Candidate] = []
    wear_counts = [i.wear_count for i in items if not i.archived] or [0]
    median_wear = statistics.median(wear_counts)
    for base, outer, shoe in itertools.product(bases, outer_options, shoe_options):
        combo = dict(base)
        if outer:
            combo["outerwear"] = outer
        if shoe:
            combo["shoes"] = shoe
        if required and required not in combo.values():
            continue
        c = Candidate(items=combo)
        if c.signature in ctx.exclude_signatures or c.signature in fb.rejected_signatures:
            continue
        if shoe is None:
            c.missing_roles.append("shoes")
        if need is not None and need >= 3.0 and outer is None:
            c.missing_roles.append("outerwear")
        _score(c, profile, ctx, fb, w, median_wear)
        cands.append(c)

    cands.sort(key=lambda c: (-c.score, sorted(str(i) for i in c.signature)))
    chosen: list[Candidate] = []
    for c in cands:  # diversify: avoid near-duplicates (share >= all-but-one core pieces)
        if all(len(c.signature & p.signature) < max(2, len(c.signature) - 1) for p in chosen):
            chosen.append(c)
        if len(chosen) >= limit:
            break
    if not chosen and cands:
        chosen = cands[:limit]
    # Optional finishing touch: a bag that fits the occasion, never required.
    bags = by.get("bag", [])
    for c in chosen:
        if bags:
            c.items["bag"] = bags[0]
    return chosen, excluded


ROLE_LABELS = {"top": "parte de cima", "bottom": "parte de baixo", "one_piece": "peça única", "outerwear": "camada",
               "shoes": "calçado", "bag": "bolsa", "accessory": "acessório"}
MISSING_MESSAGES = {
    "shoes": "Você ainda não cadastrou calçados disponíveis: o look fica incompleto. Adicione um calçado para looks completos.",
    "outerwear": "Está frio e não encontrei uma camada disponível (casaco, jaqueta, cardigã).",
    "top": "Faltam partes de cima disponíveis.",
    "bottom": "Faltam partes de baixo disponíveis.",
}


def alternatives_for(c: Candidate, role: str, items: list[ItemView], profile: ProfileView, ctx: Context,
                     fb: FeedbackSignals | None = None, weights: EngineWeights | None = None, limit: int = 3) -> list[tuple[ItemView, float]]:
    """Swap one piece keeping the rest fixed; ranked by the full outfit score."""
    fb = fb or FeedbackSignals()
    w = weights or EngineWeights()
    pool, _ = eligible(items, profile, ctx, fb)
    current = c.items.get(role)
    wear_counts = [i.wear_count for i in items if not i.archived] or [0]
    median_wear = statistics.median(wear_counts)
    out = []
    for i in pool:
        if i.category != role or (current and i.id == current.id):
            continue
        trial = Candidate(items={**c.items, role: i})
        _score(trial, profile, ctx, fb, w, median_wear)
        out.append((i, trial.score))
    out.sort(key=lambda x: -x[1])
    return out[:limit]


def explain(c: Candidate, alternatives: dict[str, list[ItemView]], weather_available: bool) -> dict:
    """Deterministic explanation. The LLM may later rephrase `resumo` only (validated)."""
    pieces = [{"role": r, "role_label": ROLE_LABELS.get(r, r), "item_id": str(i.id), "name": i.name}
              for r, i in c.items.items()]
    why = [c.notes["color"], c.notes["occasion"]]
    conditions = [c.notes["weather"]]
    if "practicality" in c.notes:
        conditions.append(c.notes["practicality"])
    extras = [c.notes[k] for k in ("underused", "recency") if k in c.notes]
    names = ", ".join(i.name for r, i in c.items.items() if r != "bag")
    resumo = f"{names}. {c.notes['occasion']} {c.notes['weather'] if weather_available else 'Sem dados de clima no momento.'}"
    swaps = []
    for role, alts in alternatives.items():
        if alts:
            swaps.append({"role": role, "role_label": ROLE_LABELS.get(role, role),
                          "suggestion": f"Troque {c.items[role].name} por {alts[0].name}.", "item_id": str(alts[0].id)})
    return {
        "source": "regras",
        "resumo": resumo,
        "por_que_funciona": why + extras,
        "condicoes": conditions,
        "trocas": swaps,
        "pecas": pieces,
        "todas_do_guarda_roupa": True,
        "faltando": [{"role": r, "message": MISSING_MESSAGES.get(r, "")} for r in c.missing_roles],
        "ajustado_ao_clima": weather_available,
    }
