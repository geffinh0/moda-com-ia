"""Preliminary personal color direction from color SAMPLES (not photos).

Privacy design: the app samples a few pixels (skin, hair, eyes, white paper) on the
device; the selfie never reaches the server. Here we:
1. White-balance the samples with the paper reference (von Kries gain in linear RGB).
2. Compute CIELAB, ITA° = atan((L*-50)/b*)·180/π (Chardon et al., 1991) for depth and the
   hue angle h* for undertone (ITA alone is incomplete — arXiv:2309.05148).
3. Map to a *direction* (temperature × depth × contrast) and a curated palette.
Confidence is at most "media": phone cameras deviate ΔE 1.8–6.6 even when calibrated
(PMC7662536). Seasonal names are offered only as an approximate equivalence.
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field

import numpy as np
from pydantic import BaseModel, Field, field_validator

from app.services import colorimetry as cm

HEX = r"^#[0-9A-Fa-f]{6}$"


class CaptureChecklist(BaseModel):
    natural_indirect_light: bool = False
    no_makeup_on_samples: bool = False
    no_filter: bool = False


class ColorSamples(BaseModel):
    skin: list[str] = Field(min_length=1, max_length=4)
    hair: str | None = Field(default=None, pattern=HEX)
    eyes: str | None = Field(default=None, pattern=HEX)
    white_reference: str | None = Field(default=None, pattern=HEX)
    checklist: CaptureChecklist = Field(default_factory=CaptureChecklist)

    @field_validator("skin")
    @classmethod
    def _hexes(cls, v: list[str]) -> list[str]:
        import re

        for h in v:
            if not re.match(HEX, h):
                raise ValueError("cor de pele deve ser hexadecimal #RRGGBB")
        return v


LIMITATIONS = [
    "É uma direção preliminar baseada em poucas amostras de cor, não um diagnóstico definitivo.",
    "Tela, processamento da câmera, balanço de branco, iluminação e maquiagem alteram as cores medidas.",
    "Não existe validação científica consolidada para sistemas de 'estações'; use o resultado como ponto de partida.",
    "Você pode corrigir o resultado a qualquer momento — sua percepção também conta.",
]

# Curated palettes (hex values are design choices, not measurements).
PALETTES: dict[str, dict[str, list[tuple[str, str]]]] = {
    "quente_claro": {
        "neutros": [("Off-white", "#F3EAD7"), ("Bege areia", "#D9C3A0"), ("Caramelo claro", "#C79A68"), ("Cinza quente", "#A39A8C")],
        "destaques": [("Coral", "#F2765A"), ("Pêssego", "#F6B38E"), ("Verde-folha", "#7DAA5B"), ("Turquesa quente", "#3BB0A3"),
                      ("Amarelo-manteiga", "#F2D27A"), ("Azul-céu quente", "#79AEDB")],
        "evitar_perto_do_rosto": [("Preto puro", "#111111"), ("Cinza frio", "#7E848C"), ("Vinho fechado", "#4E1424")],
    },
    "quente_profundo": {
        "neutros": [("Chocolate", "#5B3A29"), ("Caramelo", "#B07A44"), ("Verde-oliva", "#6B6B3A"), ("Creme", "#EBDDC2")],
        "destaques": [("Terracota", "#B5583A"), ("Mostarda", "#C79A2B"), ("Ferrugem", "#9C4A23"), ("Verde-musgo", "#4F6B3A"),
                      ("Petróleo", "#1F5F63"), ("Tomate", "#C8402E")],
        "evitar_perto_do_rosto": [("Rosa-bebê", "#F4C6D6"), ("Lavanda", "#C7B8E0"), ("Branco óptico", "#FFFFFF")],
    },
    "frio_claro": {
        "neutros": [("Branco suave", "#F4F4F2"), ("Cinza-pérola", "#C9CACC"), ("Azul-acinzentado", "#8C9BAE"), ("Rosado neutro", "#D9C3C3")],
        "destaques": [("Rosa-antigo", "#D08DA0"), ("Lavanda", "#B8A6D9"), ("Azul-hortênsia", "#7EA3D6"), ("Verde-água", "#8CC7BE"),
                      ("Framboesa suave", "#C2557A"), ("Azul-marinho suave", "#3A4A72")],
        "evitar_perto_do_rosto": [("Laranja", "#E2722B"), ("Mostarda", "#C79A2B"), ("Caramelo", "#B07A44")],
    },
    "frio_profundo": {
        "neutros": [("Preto", "#1C1C1C"), ("Branco", "#F7F7F5"), ("Grafite", "#3D4047"), ("Azul-marinho", "#1F2C4C")],
        "destaques": [("Vermelho-cereja", "#B01E3A"), ("Esmeralda", "#0F7A5A"), ("Azul-royal", "#2443A8"), ("Fúcsia", "#C2187A"),
                      ("Roxo-uva", "#5A2A82"), ("Gelo", "#DDE7EE")],
        "evitar_perto_do_rosto": [("Bege-areia", "#D9C3A0"), ("Laranja-queimado", "#C1622D"), ("Verde-oliva", "#6B6B3A")],
    },
    "neutro_claro": {
        "neutros": [("Off-white", "#EFE9DC"), ("Taupe claro", "#BFB2A3"), ("Cinza médio", "#9A9A98"), ("Jeans claro", "#8FA6C2")],
        "destaques": [("Rosa-chá", "#D9A3A0"), ("Verde-sálvia", "#9DB39A"), ("Azul-jeans", "#5F80AD"), ("Melancia suave", "#E07A7A"),
                      ("Lilás-acinzentado", "#A99BB8"), ("Amarelo-palha", "#E6D08C")],
        "evitar_perto_do_rosto": [("Neon", "#39FF14"), ("Preto puro em grande área", "#111111")],
    },
    "neutro_profundo": {
        "neutros": [("Café", "#4A3426"), ("Grafite", "#3D4047"), ("Taupe", "#8A7B6C"), ("Marfim", "#EDE3CF")],
        "destaques": [("Vinho", "#6E1F2E"), ("Verde-garrafa", "#1F4D3A"), ("Azul-petróleo", "#1F5F63"), ("Berinjela", "#4B2840"),
                      ("Vermelho-tijolo", "#9E3B2E"), ("Azul-cobalto", "#2A4FA0")],
        "evitar_perto_do_rosto": [("Pastéis muito claros", "#F3E6F0"), ("Neon", "#39FF14")],
    },
}

SEASON_APPROX = {
    "quente_claro": "Primavera",
    "quente_profundo": "Outono",
    "frio_claro": "Verão",
    "frio_profundo": "Inverno",
}

DEPTH_LABELS = [(55, "muito clara"), (41, "clara"), (28, "intermediária"), (10, "média"), (-30, "escura")]


@dataclass
class ColorResult:
    label: str
    direction: str
    temperature: str
    depth: str
    contrast: str | None
    confidence: str
    palette: dict
    measurements: dict
    limitations: list[str]
    warnings: list[str] = field(default_factory=list)
    season_approx: str | None = None


def _linear(c: np.ndarray) -> np.ndarray:
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def _delinear(c: np.ndarray) -> np.ndarray:
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, 12.92 * c, 1.055 * c ** (1 / 2.4) - 0.055) * 255


def _balance(rgb: np.ndarray, white: np.ndarray | None) -> np.ndarray:
    if white is None:
        return rgb
    w = _linear(white)
    gain = np.max(w) / np.maximum(w, 1e-4)  # equalize channels, keep brightness of the brightest
    return _delinear(_linear(rgb) * gain)


def ita_degrees(lab) -> float:
    L, _, b = lab
    return math.degrees(math.atan2(L - 50, b))


def analyze_samples(s: ColorSamples) -> ColorResult:
    warnings: list[str] = []
    white = np.array(cm.hex_to_rgb(s.white_reference), dtype=float) if s.white_reference else None
    conf = "media"
    if white is not None:
        wlab = cm.srgb_to_lab(white)
        if wlab[0] < 60:
            warnings.append("A referência branca está escura; aproxime a folha da luz.")
            conf = "baixa"
        if cm.chroma(wlab) > 25:
            warnings.append("A referência 'branca' está bem colorida — a luz pode estar muito amarela ou azul.")
            conf = "baixa"
    else:
        warnings.append("Sem referência branca, não corrigi o balanço de branco da câmera.")
        conf = "baixa"
    if not (s.checklist.natural_indirect_light and s.checklist.no_filter):
        warnings.append("Para um resultado mais confiável, use luz natural indireta e foto sem filtro.")
        conf = "baixa"
    if not s.checklist.no_makeup_on_samples:
        warnings.append("Maquiagem nas áreas amostradas muda a cor medida da pele.")
        conf = "baixa"

    skin = np.array([_balance(np.array(cm.hex_to_rgb(h), dtype=float), white) for h in s.skin])
    skin_lab = cm.srgb_to_lab(skin)
    if len(skin_lab) > 1:
        spread = max(cm.delta_e(a, b) for a in skin_lab for b in skin_lab)
        if spread > 12:
            warnings.append("As amostras de pele variam bastante entre si (sombra ou reflexo?).")
            conf = "baixa"
    mean_lab = skin_lab.mean(axis=0)
    ita = ita_degrees(mean_lab)
    hue = cm.hue_angle(mean_lab)
    depth_label = next((lbl for thr, lbl in DEPTH_LABELS if ita > thr), "muito escura")
    if hue >= 62:
        temperature = "quente"
    elif hue <= 52:
        temperature = "frio"
    else:
        temperature = "neutro"
    lightness_band = "claro" if mean_lab[0] >= 62 else "profundo"

    contrast = None
    hair_lab = cm.srgb_to_lab(_balance(np.array(cm.hex_to_rgb(s.hair), dtype=float), white)) if s.hair else None
    eyes_lab = cm.srgb_to_lab(_balance(np.array(cm.hex_to_rgb(s.eyes), dtype=float), white)) if s.eyes else None
    if hair_lab is not None:
        dl = abs(mean_lab[0] - hair_lab[0])
        contrast = "alto" if dl > 45 else ("médio" if dl > 25 else "baixo")
        if contrast == "alto" and temperature != "quente":
            lightness_band = "profundo"  # high contrast reads better with deeper, clearer colors

    direction = f"{temperature}_{lightness_band}"
    raw = PALETTES[direction]
    palette = {group: [{"name": n, "hex": h, "wardrobe_key": cm.nearest_color_key(cm.hex_to_rgb(h))[0]} for n, h in colors]
               for group, colors in raw.items()}
    temp_txt = {"quente": "Subtom quente", "frio": "Subtom frio", "neutro": "Subtom neutro"}[temperature]
    label = f"{temp_txt} · {'cores claras e suaves' if lightness_band == 'claro' else 'cores profundas'}"
    if contrast:
        label += f" · contraste {contrast}"
    measurements = {
        "skin_lab": [round(float(x), 1) for x in mean_lab],
        "ita_degrees": round(ita, 1),
        "hue_degrees": round(hue, 1),
        "depth_category": depth_label,
        "white_balanced": white is not None,
        "hair_lab": [round(float(x), 1) for x in hair_lab] if hair_lab is not None else None,
        "eyes_lab": [round(float(x), 1) for x in eyes_lab] if eyes_lab is not None else None,
    }
    return ColorResult(label=label, direction=direction, temperature=temperature, depth=depth_label, contrast=contrast,
                       confidence=conf, palette=palette, measurements=measurements, limitations=list(LIMITATIONS),
                       warnings=warnings, season_approx=SEASON_APPROX.get(direction))


def palette_for_direction(direction: str) -> dict:
    if direction not in PALETTES:
        raise KeyError(direction)
    return {group: [{"name": n, "hex": h, "wardrobe_key": cm.nearest_color_key(cm.hex_to_rgb(h))[0]} for n, h in colors]
            for group, colors in PALETTES[direction].items()}


def wardrobe_keys_from_palette(palette: dict) -> list[str]:
    keys: list[str] = []
    for group in ("neutros", "destaques"):
        for c in palette.get(group, []):
            if c.get("wardrobe_key") and c["wardrobe_key"] not in keys:
                keys.append(c["wardrobe_key"])
    return keys
