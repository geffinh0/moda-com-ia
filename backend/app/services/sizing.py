"""Size recommendation from a brand size chart with provenance.

Rules (docs/AI_PIPELINE.md#tamanhos):
- Recommend only from a chart for the requested brand + category; never convert sizes
  between brands and never invent a chart.
- Body charts compare body measurements with each size's range. Garment charts compare
  the garment measurement with body + an ease allowance taken from the fit preference.
- Always return the measurements used, the chart source/date, caveats and a confidence.
  Confidence is never "certeza": a photo-free chart match is at best "alta".
"""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date

from pydantic import BaseModel, Field, field_validator, model_validator

from app.domain import MEASUREMENT_KEYS

IN_TO_CM = 2.54


class Range(BaseModel):
    min: float = Field(gt=0, lt=400)
    max: float = Field(gt=0, lt=400)

    @model_validator(mode="after")
    def _order(self) -> "Range":
        if self.max < self.min:
            raise ValueError("max menor que min")
        return self


class ChartSize(BaseModel):
    label: str = Field(min_length=1, max_length=20)
    measurements: dict[str, Range]

    @field_validator("measurements")
    @classmethod
    def _keys(cls, v: dict[str, Range]) -> dict[str, Range]:
        unknown = set(v) - set(MEASUREMENT_KEYS)
        if unknown:
            raise ValueError(f"medidas desconhecidas: {sorted(unknown)}")
        if not v:
            raise ValueError("tamanho sem medidas")
        return v


class ChartData(BaseModel):
    key_measurements: list[str] = Field(min_length=1)
    sizes: list[ChartSize] = Field(min_length=1)
    notes: str | None = None

    @model_validator(mode="after")
    def _consistent(self) -> "ChartData":
        for s in self.sizes:
            missing = set(self.key_measurements) - set(s.measurements)
            if missing:
                raise ValueError(f"tamanho {s.label} sem medidas-chave {sorted(missing)}")
        labels = [s.label for s in self.sizes]
        if len(set(labels)) != len(labels):
            raise ValueError("rótulos de tamanho repetidos")
        return self


def to_cm(value: float, unit: str) -> float:
    if unit == "cm":
        return value
    if unit == "in":
        return round(value * IN_TO_CM, 1)
    raise ValueError("unidade não suportada")


# Ease (garment minus body circumference, cm) by fit preference. Heuristic, documented.
EASE_BY_FIT = {"justo": (0, 3), "ajustado": (2, 6), "regular": (5, 10), "solto": (9, 16), "oversized": (15, 30)}


@dataclass
class ChartInfo:
    id: str
    brand: str
    category: str
    line: str | None
    measurement_basis: str  # body | garment
    unit: str
    source_url: str | None
    source_type: str
    checked_at: date
    status: str
    data: ChartData


@dataclass
class SizeResult:
    status: str  # recomendado | entre_tamanhos | fora_da_tabela | faltam_medidas
    suggested_size: str | None
    confidence: str  # alta | media | baixa
    measurements_used: dict[str, float]
    per_measurement: list[dict] = field(default_factory=list)
    reasons: list[str] = field(default_factory=list)
    caveats: list[str] = field(default_factory=list)
    missing_measurements: list[str] = field(default_factory=list)
    alternative_size: str | None = None

    def to_dict(self) -> dict:
        return self.__dict__.copy()


GENERAL_CAVEATS = [
    "Nenhuma tabela garante caimento perfeito: modelagem, tecido e elasticidade mudam a sensação da peça.",
    "Confira a política de troca da loja antes de comprar.",
]
STALE_DAYS = 365
_ORDER_CONF = ["baixa", "media", "alta"]


def _lower(conf: str) -> str:
    return _ORDER_CONF[max(0, _ORDER_CONF.index(conf) - 1)]


def _label(key: str) -> str:
    return MEASUREMENT_KEYS[key]["label"].lower()


def recommend_size(chart: ChartInfo, body_cm: dict[str, float], fit_preference: str | None, today: date) -> SizeResult:
    data = chart.data
    unit = chart.unit
    keys = data.key_measurements
    used = {k: body_cm[k] for k in keys if k in body_cm}
    missing = [k for k in keys if k not in body_cm]
    caveats = list(GENERAL_CAVEATS)
    if chart.status == "demo":
        caveats.insert(0, "Tabela de DEMONSTRAÇÃO (marca fictícia) — não use para comprar.")
    age = (today - chart.checked_at).days
    if age > STALE_DAYS:
        caveats.insert(0, f"A tabela foi conferida em {chart.checked_at:%d/%m/%Y}; pode estar desatualizada.")

    if not used:
        return SizeResult("faltam_medidas", None, "baixa", {}, missing_measurements=missing,
                          reasons=[f"Esta tabela usa {', '.join(_label(k) for k in keys)}. Informe essas medidas para eu comparar."],
                          caveats=caveats)

    sizes = data.sizes
    per: list[dict] = []
    best_for_key: dict[str, int] = {}
    fit = fit_preference or "regular"
    for k, value in used.items():
        ranges = [(idx, s.measurements[k]) for idx, s in enumerate(sizes)]
        if chart.measurement_basis == "garment":
            lo_e, hi_e = EASE_BY_FIT.get(fit, EASE_BY_FIT["regular"])
            target = (lo_e + hi_e) / 2
            # Use the garment range midpoint as the garment measurement for that size.
            scored = [(idx, abs((to_cm((r.min + r.max) / 2, unit) - value) - target)) for idx, r in ranges]
            idx, dev = min(scored, key=lambda x: x[1])
            inside = dev <= (hi_e - lo_e) / 2 + 1
            best_for_key[k] = idx
            per.append({"measurement": k, "value_cm": value, "size": sizes[idx].label, "inside_range": inside,
                        "detail": f"folga estimada para caimento {fit}"})
            continue
        containing = [idx for idx, r in ranges if to_cm(r.min, unit) <= value <= to_cm(r.max, unit)]
        if containing:
            if len(containing) > 1:  # overlapping ranges -> fit preference decides
                idx = containing[-1] if fit in ("solto", "oversized") else containing[0] if fit in ("justo", "ajustado") else \
                    min(containing, key=lambda i: abs((to_cm(ranges[i][1].min, unit) + to_cm(ranges[i][1].max, unit)) / 2 - value))
            else:
                idx = containing[0]
            r = ranges[idx][1]
            edge = min(value - to_cm(r.min, unit), to_cm(r.max, unit) - value) <= 1.0
            best_for_key[k] = idx
            per.append({"measurement": k, "value_cm": value, "size": sizes[idx].label, "inside_range": True,
                        "range_cm": [to_cm(r.min, unit), to_cm(r.max, unit)], "near_edge": edge})
        else:
            lowest = to_cm(ranges[0][1].min, unit)
            highest = to_cm(ranges[-1][1].max, unit)
            if value > highest:
                per.append({"measurement": k, "value_cm": value, "size": None, "inside_range": False, "beyond": "acima",
                            "chart_limit_cm": highest})
                best_for_key[k] = -1
            elif value < lowest:
                per.append({"measurement": k, "value_cm": value, "size": None, "inside_range": False, "beyond": "abaixo",
                            "chart_limit_cm": lowest})
                best_for_key[k] = -2
            else:  # in a gap between sizes: take the larger neighbour
                idx = next(i for i, r in ranges if to_cm(r.min, unit) > value)
                best_for_key[k] = idx
                per.append({"measurement": k, "value_cm": value, "size": sizes[idx].label, "inside_range": False,
                            "detail": "entre duas faixas da tabela"})

    if any(v < 0 for v in best_for_key.values()):
        out = [p for p in per if p.get("beyond")]
        reasons = [
            f"Seu(sua) {_label(p['measurement'])} ({p['value_cm']:g} cm) está {p['beyond']} da faixa desta tabela "
            f"(limite {p['chart_limit_cm']:g} cm)." for p in out
        ]
        reasons.append("Não vou chutar um tamanho fora da tabela. Procure outra linha da marca (ex.: plus size) "
                       "ou as medidas da própria peça.")
        return SizeResult("fora_da_tabela", None, "baixa", used, per, reasons, caveats, missing)

    idxs = sorted(set(best_for_key.values()))
    reasons: list[str] = []
    if len(idxs) == 1:
        chosen = idxs[0]
        status = "recomendado"
        conf = "alta" if chart.measurement_basis == "body" else "media"
        reasons.append(f"Todas as medidas usadas apontam para {sizes[chosen].label}.")
        if any(p.get("near_edge") for p in per):
            conf = _lower(conf)
            reasons.append("Alguma medida está a menos de 1 cm do limite da faixa.")
        alternative = None
    else:
        status = "entre_tamanhos"
        span = idxs[-1] - idxs[0]
        chosen = idxs[-1] if fit not in ("justo", "ajustado") else idxs[0]
        alternative = sizes[idxs[0] if chosen == idxs[-1] else idxs[-1]].label
        conf = "media" if span == 1 else "baixa"
        detail = "; ".join(f"{_label(p['measurement'])} → {p['size']}" for p in per if p.get("size"))
        reasons.append(f"Suas medidas caem em tamanhos diferentes ({detail}).")
        if chosen == idxs[-1]:
            reasons.append(f"Sugiro {sizes[chosen].label} para não ficar apertado; {alternative} pode servir se você "
                           "preferir mais ajustado ou se o tecido tiver elasticidade.")
        else:
            reasons.append(f"Como você prefere caimento {fit}, sugiro {sizes[chosen].label}; {alternative} se quiser mais folga.")
    if missing:
        conf = _lower(conf)
        reasons.append(f"Faltou {', '.join(_label(k) for k in missing)}; informe para mais precisão.")
    if chart.measurement_basis == "garment":
        reasons.append("Esta tabela traz medidas da peça (não do corpo); usei uma folga estimada para o caimento escolhido.")
    if age > STALE_DAYS or chart.status == "demo":
        conf = "baixa"
    return SizeResult(status, sizes[chosen].label, conf, used, per, reasons, caveats, missing, alternative)
