import io

import numpy as np
import pytest
from PIL import Image

from app.providers.vision import HeuristicGarmentVision
from app.services import colorimetry as cm
from app.services.color_analysis import CaptureChecklist, ColorSamples, analyze_samples, wardrobe_keys_from_palette
from app.services.images import ImageValidationError, validate_and_normalize

GOOD = CaptureChecklist(natural_indirect_light=True, no_makeup_on_samples=True, no_filter=True)


def test_lab_roundtrip_and_known_values():
    lab = cm.srgb_to_lab(np.array([255, 255, 255]))
    assert lab[0] == pytest.approx(100, abs=0.1) and abs(lab[1]) < 0.5 and abs(lab[2]) < 0.5
    rgb = cm.lab_to_srgb(cm.srgb_to_lab(np.array([120, 60, 200])))
    assert np.allclose(rgb, [120, 60, 200], atol=1)
    assert cm.nearest_color_key((30, 44, 76))[0] == "azul_marinho"


def test_warm_light_skin_direction():
    r = analyze_samples(ColorSamples(skin=["#F2C9A0", "#F0C59C"], hair="#C89A5A", white_reference="#F4F2EE", checklist=GOOD))
    assert r.temperature == "quente" and r.direction.startswith("quente")
    assert r.confidence == "media"  # never "alta" from photos
    assert r.limitations and any("preliminar" in x for x in r.limitations)


def test_cool_deep_high_contrast():
    r = analyze_samples(ColorSamples(skin=["#8D5A4F"], hair="#141214", white_reference="#F5F5F5", checklist=GOOD))
    assert r.temperature == "frio" and r.direction == "frio_profundo" and r.contrast == "médio"
    assert r.season_approx == "Inverno"
    light_cool_dark_hair = analyze_samples(ColorSamples(skin=["#E8BEAC"], hair="#141214", white_reference="#F5F5F5", checklist=GOOD))
    assert light_cool_dark_hair.contrast == "alto" and light_cool_dark_hair.direction == "frio_profundo"


def test_white_balance_corrects_yellow_cast():
    # Same skin under warm light: yellow-tinted white reference should pull undertone back.
    raw = analyze_samples(ColorSamples(skin=["#D8A890"], checklist=GOOD))
    corrected = analyze_samples(ColorSamples(skin=["#D8A890"], white_reference="#F2E6C8", checklist=GOOD))
    assert corrected.measurements["hue_degrees"] < raw.measurements["hue_degrees"]


def test_low_confidence_without_reference_or_checklist():
    r = analyze_samples(ColorSamples(skin=["#C68E6E"]))
    assert r.confidence == "baixa" and len(r.warnings) >= 2


def test_inconsistent_samples_flagged():
    r = analyze_samples(ColorSamples(skin=["#F0D0C0", "#704030"], white_reference="#F5F5F5", checklist=GOOD))
    assert r.confidence == "baixa" and any("variam" in w for w in r.warnings)


def test_palette_maps_to_wardrobe_vocabulary():
    r = analyze_samples(ColorSamples(skin=["#8D5A4F"], hair="#141214", white_reference="#F5F5F5", checklist=GOOD))
    keys = wardrobe_keys_from_palette(r.palette)
    assert "preto" in keys and len(keys) >= 4


def test_invalid_hex_rejected():
    with pytest.raises(ValueError):
        ColorSamples(skin=["red"])


def _png(color, size=(200, 240), bg=(245, 245, 245), box=True):
    img = Image.new("RGB", size, bg)
    if box:
        for x in range(50, 150):
            for y in range(40, 200):
                img.putpixel((x, y), color)
    buf = io.BytesIO()
    img.save(buf, "PNG")
    return buf.getvalue()


def test_heuristic_vision_finds_garment_color_on_plain_background():
    data = _png((31, 44, 76))
    analysis = HeuristicGarmentVision().analyze(Image.open(io.BytesIO(data)))
    colors = analysis.attributes["dominant_colors"].value
    assert colors[0] == "azul_marinho"
    assert analysis.attributes["pattern"].value == "liso"
    assert "category" not in analysis.attributes  # never guesses category


def test_image_validation():
    ok = validate_and_normalize(_png((200, 30, 30)), 5_000_000)
    assert ok.width == 200 and ok.thumb_bytes and ok.original_type == "image/jpeg"
    with pytest.raises(ImageValidationError):
        validate_and_normalize(b"not an image", 5_000_000)
    with pytest.raises(ImageValidationError):
        validate_and_normalize(_png((1, 2, 3)), 100)
    with pytest.raises(ImageValidationError):
        validate_and_normalize(b"", 100)
    tiny = io.BytesIO()
    Image.new("RGB", (10, 10)).save(tiny, "PNG")
    with pytest.raises(ImageValidationError):
        validate_and_normalize(tiny.getvalue(), 5_000_000)


def test_exif_is_stripped():
    img = Image.new("RGB", (100, 100), (10, 120, 50))
    exif = Image.Exif()
    exif[0x010F] = "CameraMaker"
    buf = io.BytesIO()
    img.save(buf, "JPEG", exif=exif)
    out = validate_and_normalize(buf.getvalue(), 5_000_000)
    assert not Image.open(io.BytesIO(out.original_bytes)).getexif()
