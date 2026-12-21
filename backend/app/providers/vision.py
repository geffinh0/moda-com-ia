"""GarmentVisionProvider and BackgroundRemovalProvider.

MVP provider ``HeuristicGarmentVision`` runs locally and only claims what pixels can
support: dominant colors (k-means in CIELAB, background estimated from the image border
or from an alpha channel) and a rough plain-vs-patterned estimate. It does NOT guess the
category: the user picks it. Every suggestion carries a confidence and the provider name,
and the user confirms or edits all of it before saving.
"""

from __future__ import annotations

import io
from dataclasses import dataclass, field
from typing import Protocol

import numpy as np
from PIL import Image

from app.config import Settings
from app.services import colorimetry as cm


@dataclass
class AttributeSuggestion:
    value: object
    confidence: str  # alta | media | baixa
    note: str | None = None


@dataclass
class GarmentAnalysis:
    provider: str
    attributes: dict[str, AttributeSuggestion] = field(default_factory=dict)
    warnings: list[str] = field(default_factory=list)

    def to_dict(self) -> dict:
        return {
            "provider": self.provider,
            "attributes": {k: {"value": v.value, "confidence": v.confidence, "note": v.note} for k, v in self.attributes.items()},
            "warnings": self.warnings,
        }


class GarmentVisionProvider(Protocol):
    name: str

    def analyze(self, image: Image.Image) -> GarmentAnalysis: ...


class BackgroundRemovalProvider(Protocol):
    name: str

    def remove(self, image: Image.Image) -> Image.Image | None: ...


class NoBackgroundRemoval:
    name = "none"

    def remove(self, image: Image.Image) -> Image.Image | None:  # noqa: ARG002
        return None


BLOCKED_REMBG_PREFIXES = ("bria",)  # BRIA RMBG weights are non-commercial (docs/research/OPEN_SOURCE_EVALUATION.md)


class RembgBackgroundRemoval:
    """Optional: `pip install "rembg[cpu]"` and set BACKGROUND_PROVIDER=rembg.
    Uses an explicitly pinned, commercially licensed model (default birefnet-general-lite, MIT)."""

    name = "rembg"

    def __init__(self, model_name: str = "birefnet-general-lite"):
        if model_name.startswith(BLOCKED_REMBG_PREFIXES):
            raise ValueError("Modelo de remoção de fundo com licença não comercial bloqueado.")
        from rembg import new_session  # imported lazily: optional dependency

        self._session = new_session(model_name)
        self.model_name = model_name

    def remove(self, image: Image.Image) -> Image.Image | None:
        from rembg import remove

        return remove(image, session=self._session)


def _foreground_pixels(img: Image.Image) -> tuple[np.ndarray, str]:
    small = img.convert("RGBA")
    small.thumbnail((160, 160))
    arr = np.asarray(small).astype(np.float64)
    rgb, alpha = arr[..., :3], arr[..., 3]
    if (alpha < 250).mean() > 0.05:  # already has transparency (background removed)
        return rgb[alpha > 200], "alpha"
    h, w = alpha.shape
    border = np.concatenate([rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]])
    border_lab = cm.srgb_to_lab(border)
    bg_centers, bg_counts = cm.kmeans(border_lab, 2)
    lab = cm.srgb_to_lab(rgb.reshape(-1, 3))
    dist = np.min(np.linalg.norm(lab[:, None, :] - bg_centers[None, :, :], axis=-1), axis=1)
    mask = dist > 12
    # Keep the central region if the heuristic removed almost everything.
    if mask.mean() < 0.05:
        cy, cx = np.mgrid[0:h, 0:w]
        central = ((abs(cy - h / 2) < h / 4) & (abs(cx - w / 2) < w / 4)).reshape(-1)
        return rgb.reshape(-1, 3)[central], "center"
    return rgb.reshape(-1, 3)[mask], "border"


class HeuristicGarmentVision:
    name = "heuristic-local-v1"

    def analyze(self, image: Image.Image) -> GarmentAnalysis:
        result = GarmentAnalysis(provider=self.name)
        pixels, method = _foreground_pixels(image)
        if len(pixels) < 50:
            result.warnings.append("Não consegui separar a peça do fundo. Informe as cores manualmente.")
            return result
        lab = cm.srgb_to_lab(pixels)
        centers, counts = cm.kmeans(lab, 4)
        share = counts / counts.sum()
        colors: list[dict] = []
        for c, s in zip(centers, share, strict=True):
            if s < 0.12:
                continue
            rgb = cm.lab_to_srgb(c)
            key, dist = cm.nearest_color_key(rgb)
            if any(x["key"] == key for x in colors):
                next(x for x in colors if x["key"] == key)["share"] += round(float(s), 2)
                continue
            colors.append({"key": key, "hex": cm.rgb_to_hex(rgb), "share": round(float(s), 2), "delta_e": round(dist, 1)})
        main_conf = "media" if method != "center" else "baixa"
        if colors and colors[0]["delta_e"] > 20:
            main_conf = "baixa"
        result.attributes["dominant_colors"] = AttributeSuggestion(
            [c["key"] for c in colors[:3]], main_conf,
            "Cores estimadas pelos pixels da foto; a iluminação e a câmera podem alterar o tom.",
        )
        result.attributes["color_hex"] = AttributeSuggestion([c["hex"] for c in colors[:3]], main_conf)
        # Pattern: share of the main cluster and spread of lightness within the garment.
        l_std = float(np.std(lab[:, 0]))
        if share[0] > 0.75 and l_std < 12:
            result.attributes["pattern"] = AttributeSuggestion("liso", "media")
        elif len(colors) >= 3 and share[0] < 0.55:
            result.attributes["pattern"] = AttributeSuggestion(
                "estampado", "baixa", "Várias cores relevantes; pode ser estampa ou sombra na foto."
            )
        if method == "center":
            result.warnings.append("O fundo parece complexo; as cores podem incluir o fundo. Fotografe sobre uma superfície lisa.")
        return result


def build_vision(settings: Settings) -> GarmentVisionProvider | None:
    return HeuristicGarmentVision() if settings.vision_provider == "heuristic" else None


def build_background(settings: Settings) -> BackgroundRemovalProvider:
    if settings.background_provider == "rembg":
        return RembgBackgroundRemoval()
    return NoBackgroundRemoval()


def load_image(data: bytes) -> Image.Image:
    img = Image.open(io.BytesIO(data))
    img.load()
    return img
