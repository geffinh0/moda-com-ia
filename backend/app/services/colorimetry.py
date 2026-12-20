"""Color math: sRGB <-> CIELAB (D65), CIEDE76 distance, small k-means, vocabulary matching.

Formulas: IEC 61966-2-1 (sRGB transfer), CIE 1976 L*a*b* with D65 white point.
"""

from __future__ import annotations

import math

import numpy as np

from app.domain import COLORS

_M = np.array([[0.4124564, 0.3575761, 0.1804375],
               [0.2126729, 0.7151522, 0.0721750],
               [0.0193339, 0.1191920, 0.9503041]])
_WHITE = np.array([0.95047, 1.0, 1.08883])


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    if len(h) != 6:
        raise ValueError("cor hexadecimal inválida")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def rgb_to_hex(rgb) -> str:
    r, g, b = (int(max(0, min(255, round(float(c))))) for c in rgb)
    return f"#{r:02X}{g:02X}{b:02X}"


def srgb_to_lab(rgb: np.ndarray) -> np.ndarray:
    """rgb: (..., 3) in 0..255 -> Lab (..., 3)."""
    c = np.asarray(rgb, dtype=np.float64) / 255.0
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    xyz = lin @ _M.T / _WHITE
    eps, kappa = 216 / 24389, 24389 / 27
    f = np.where(xyz > eps, np.cbrt(xyz), (kappa * xyz + 16) / 116)
    L = 116 * f[..., 1] - 16
    a = 500 * (f[..., 0] - f[..., 1])
    b = 200 * (f[..., 1] - f[..., 2])
    return np.stack([L, a, b], axis=-1)


def lab_to_srgb(lab: np.ndarray) -> np.ndarray:
    lab = np.asarray(lab, dtype=np.float64)
    fy = (lab[..., 0] + 16) / 116
    fx = fy + lab[..., 1] / 500
    fz = fy - lab[..., 2] / 200
    eps, kappa = 216 / 24389, 24389 / 27
    def inv(t):
        return np.where(t ** 3 > eps, t ** 3, (116 * t - 16) / kappa)
    xyz = np.stack([inv(fx), np.where(lab[..., 0] > kappa * eps, fy ** 3, lab[..., 0] / kappa), inv(fz)], axis=-1) * _WHITE
    lin = xyz @ np.linalg.inv(_M).T
    lin = np.clip(lin, 0, 1)
    c = np.where(lin <= 0.0031308, 12.92 * lin, 1.055 * lin ** (1 / 2.4) - 0.055)
    return np.clip(c * 255, 0, 255)


def delta_e(lab1, lab2) -> float:
    return float(np.linalg.norm(np.asarray(lab1) - np.asarray(lab2)))


_VOCAB = {k: srgb_to_lab(np.array(hex_to_rgb(v[1]))) for k, v in COLORS.items()}


def nearest_color_key(rgb) -> tuple[str, float]:
    lab = srgb_to_lab(np.asarray(rgb, dtype=np.float64))
    best = min(_VOCAB.items(), key=lambda kv: delta_e(lab, kv[1]))
    return best[0], delta_e(lab, best[1])


def kmeans(points: np.ndarray, k: int, iters: int = 20, seed: int = 7) -> tuple[np.ndarray, np.ndarray]:
    """Deterministic k-means (k-means++ init). Returns (centers, counts) sorted by count desc."""
    n = len(points)
    k = max(1, min(k, n))
    rng = np.random.default_rng(seed)
    centers = [points[rng.integers(n)]]
    for _ in range(1, k):
        d = np.min(((points[:, None, :] - np.array(centers)[None]) ** 2).sum(-1), axis=1)
        if d.sum() == 0:
            break
        centers.append(points[rng.choice(n, p=d / d.sum())])
    centers = np.array(centers)
    for _ in range(iters):
        labels = np.argmin(((points[:, None, :] - centers[None]) ** 2).sum(-1), axis=1)
        new = np.array([points[labels == i].mean(0) if np.any(labels == i) else centers[i] for i in range(len(centers))])
        if np.allclose(new, centers, atol=1e-3):
            break
        centers = new
    labels = np.argmin(((points[:, None, :] - centers[None]) ** 2).sum(-1), axis=1)
    counts = np.bincount(labels, minlength=len(centers))
    order = np.argsort(-counts)
    return centers[order], counts[order]


def hue_angle(lab) -> float:
    return math.degrees(math.atan2(lab[2], lab[1])) % 360


def chroma(lab) -> float:
    return math.hypot(lab[1], lab[2])
