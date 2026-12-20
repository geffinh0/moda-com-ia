"""Upload validation and normalization.

- Accept only JPEG/PNG/WEBP verified by decoding (not by extension or client header).
- Reject oversized payloads and decompression bombs.
- Strip EXIF/GPS metadata by re-encoding pixels only; apply EXIF orientation first.
- Produce a bounded "original" (max 2048 px) and a 512 px thumbnail.
"""

from __future__ import annotations

import io
from dataclasses import dataclass

from PIL import Image, ImageOps, UnidentifiedImageError

ALLOWED_FORMATS = {"JPEG": "image/jpeg", "PNG": "image/png", "WEBP": "image/webp"}
MAX_PIXELS = 40_000_000
Image.MAX_IMAGE_PIXELS = MAX_PIXELS


class ImageValidationError(ValueError):
    pass


@dataclass
class ProcessedImage:
    image: Image.Image
    original_bytes: bytes
    original_type: str
    thumb_bytes: bytes
    width: int
    height: int


def _encode(img: Image.Image, max_side: int, quality: int = 85) -> tuple[bytes, str]:
    out = img.copy()
    out.thumbnail((max_side, max_side))
    buf = io.BytesIO()
    if out.mode in ("RGBA", "LA", "P"):
        out = out.convert("RGBA")
        out.save(buf, "WEBP", quality=quality, method=4)
        return buf.getvalue(), "image/webp"
    out.convert("RGB").save(buf, "JPEG", quality=quality, optimize=True, progressive=True)
    return buf.getvalue(), "image/jpeg"


def validate_and_normalize(data: bytes, max_bytes: int) -> ProcessedImage:
    if not data:
        raise ImageValidationError("Arquivo vazio.")
    if len(data) > max_bytes:
        raise ImageValidationError(f"Imagem maior que {max_bytes // (1024 * 1024)} MB.")
    try:
        probe = Image.open(io.BytesIO(data))
        fmt = probe.format
        probe.verify()
    except (UnidentifiedImageError, OSError, Image.DecompressionBombError, SyntaxError) as exc:
        raise ImageValidationError("Arquivo não é uma imagem válida.") from exc
    if fmt not in ALLOWED_FORMATS:
        raise ImageValidationError("Formato não suportado. Use JPEG, PNG ou WEBP.")
    try:
        img = Image.open(io.BytesIO(data))
        img.load()
    except (OSError, Image.DecompressionBombError) as exc:
        raise ImageValidationError("Não foi possível ler a imagem.") from exc
    img = ImageOps.exif_transpose(img)  # apply orientation, then re-encode without metadata
    if min(img.size) < 64:
        raise ImageValidationError("Imagem muito pequena (mínimo 64 px).")
    original, otype = _encode(img, 2048)
    thumb, _ = _encode(img, 512, quality=80)
    return ProcessedImage(img, original, otype, thumb, img.width, img.height)


def encode_thumbnail(img: Image.Image) -> tuple[bytes, str]:
    return _encode(img, 512, quality=80)
