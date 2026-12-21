from datetime import date

import pytest
from pydantic import ValidationError

from app.services.sizing import ChartData, ChartInfo, recommend_size, to_cm

TODAY = date(2026, 12, 20)

# Fictitious DEMO chart (not a real brand) used only in tests.
DATA = {
    "key_measurements": ["busto", "cintura", "quadril"],
    "sizes": [
        {"label": "P", "measurements": {"busto": {"min": 84, "max": 90}, "cintura": {"min": 66, "max": 72}, "quadril": {"min": 92, "max": 98}}},
        {"label": "M", "measurements": {"busto": {"min": 90, "max": 96}, "cintura": {"min": 72, "max": 78}, "quadril": {"min": 98, "max": 104}}},
        {"label": "G", "measurements": {"busto": {"min": 96, "max": 104}, "cintura": {"min": 78, "max": 86}, "quadril": {"min": 104, "max": 112}}},
        {"label": "G1", "measurements": {"busto": {"min": 104, "max": 112}, "cintura": {"min": 86, "max": 94}, "quadril": {"min": 112, "max": 120}}},
        {"label": "G4", "measurements": {"busto": {"min": 128, "max": 136}, "cintura": {"min": 110, "max": 118}, "quadril": {"min": 136, "max": 144}}},
    ],
}


def chart(basis="body", checked=TODAY, status="active", data=DATA, unit="cm"):
    return ChartInfo(id="x", brand="Marca Demo", category="blusa", line=None, measurement_basis=basis, unit=unit,
                     source_url="https://exemplo.invalid", source_type="demo", checked_at=checked, status=status,
                     data=ChartData.model_validate(data))


def test_single_size_high_confidence():
    r = recommend_size(chart(), {"busto": 93, "cintura": 75, "quadril": 101}, "regular", TODAY)
    assert r.status == "recomendado" and r.suggested_size == "M" and r.confidence == "alta"
    assert r.measurements_used == {"busto": 93, "cintura": 75, "quadril": 101}
    assert any("caimento perfeito" in c for c in r.caveats)


def test_near_edge_lowers_confidence():
    r = recommend_size(chart(), {"busto": 90.5, "cintura": 75, "quadril": 101}, "regular", TODAY)
    assert r.suggested_size == "M" and r.confidence == "media"


def test_between_sizes_prefers_larger_unless_fitted():
    body = {"busto": 99, "cintura": 75, "quadril": 101}
    r = recommend_size(chart(), body, "regular", TODAY)
    assert r.status == "entre_tamanhos" and r.suggested_size == "G" and r.alternative_size == "M"
    assert r.confidence == "media"
    r2 = recommend_size(chart(), body, "ajustado", TODAY)
    assert r2.suggested_size == "M" and r2.alternative_size == "G"


def test_plus_size_supported_and_out_of_chart_is_honest():
    r = recommend_size(chart(), {"busto": 130, "cintura": 112, "quadril": 140}, "regular", TODAY)
    assert r.suggested_size == "G4"
    out = recommend_size(chart(), {"busto": 150, "cintura": 112, "quadril": 140}, "regular", TODAY)
    assert out.status == "fora_da_tabela" and out.suggested_size is None and out.confidence == "baixa"
    assert "Não vou chutar" in " ".join(out.reasons)


def test_missing_measurements():
    r = recommend_size(chart(), {}, "regular", TODAY)
    assert r.status == "faltam_medidas" and r.suggested_size is None
    partial = recommend_size(chart(), {"busto": 93}, "regular", TODAY)
    assert partial.suggested_size == "M" and partial.confidence == "media"
    assert set(partial.missing_measurements) == {"cintura", "quadril"}


def test_stale_and_demo_charts_flagged():
    r = recommend_size(chart(checked=date(2024, 1, 1)), {"busto": 93, "cintura": 75, "quadril": 101}, None, TODAY)
    assert r.confidence == "baixa" and "desatualizada" in r.caveats[0]
    d = recommend_size(chart(status="demo"), {"busto": 93, "cintura": 75, "quadril": 101}, None, TODAY)
    assert "DEMONSTRAÇÃO" in d.caveats[0] and d.confidence == "baixa"


def test_inch_chart_converted():
    inch = {"key_measurements": ["busto"], "sizes": [
        {"label": "S", "measurements": {"busto": {"min": 33, "max": 35}}},
        {"label": "M", "measurements": {"busto": {"min": 35, "max": 37}}}]}
    r = recommend_size(chart(data=inch, unit="in"), {"busto": 91}, None, TODAY)  # 35.8 in
    assert r.suggested_size == "M"
    assert to_cm(10, "in") == 25.4


def test_garment_chart_uses_ease_by_fit():
    garment = {"key_measurements": ["busto"], "sizes": [
        {"label": "P", "measurements": {"busto": {"min": 96, "max": 98}}},
        {"label": "M", "measurements": {"busto": {"min": 102, "max": 104}}},
        {"label": "G", "measurements": {"busto": {"min": 110, "max": 112}}}]}
    regular = recommend_size(chart(basis="garment", data=garment), {"busto": 95}, "regular", TODAY)
    solto = recommend_size(chart(basis="garment", data=garment), {"busto": 95}, "solto", TODAY)
    assert regular.suggested_size == "M" and solto.suggested_size == "G"
    assert regular.confidence == "media"


def test_chart_validation_rejects_bad_data():
    with pytest.raises(ValidationError):
        ChartData.model_validate({"key_measurements": ["busto"], "sizes": [{"label": "P", "measurements": {"cintura": {"min": 1, "max": 2}}}]})
    with pytest.raises(ValidationError):
        ChartData.model_validate({"key_measurements": ["busto"], "sizes": [{"label": "P", "measurements": {"busto": {"min": 9, "max": 2}}}]})
    with pytest.raises(ValidationError):
        ChartData.model_validate({"key_measurements": ["xpto"], "sizes": [{"label": "P", "measurements": {"xpto": {"min": 1, "max": 2}}}]})
