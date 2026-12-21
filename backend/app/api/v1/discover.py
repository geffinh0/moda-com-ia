"""Color analysis, sizing, weather, privacy."""

from __future__ import annotations

from datetime import date

from fastapi import APIRouter, Query
from sqlalchemy import func, select

from app.config import get_settings
from app.deps import DB, CurrentUser, ProvidersDep, parse_uuid
from app.errors import AppError, not_found
from app.models import BodyMeasurement, ColorProfile, SizeChart, SizeRecommendation, StyleProfile
from app.providers.weather import WeatherProviderError
from app.schemas import ColorCorrectionIn, SizeChartOut, SizeRecommendIn
from app.services import audit, consent, privacy
from app.services.color_analysis import LIMITATIONS, ColorSamples, analyze_samples, palette_for_direction
from app.services.sizing import ChartData, ChartInfo, recommend_size

router = APIRouter()

# ---------------------------------------------------------------- color


def _color_out(cp: ColorProfile) -> dict:
    return {"id": str(cp.id), "result_label": cp.result_label, "palette": cp.palette_data, "measurements": cp.measurements,
            "confidence": cp.confidence, "limitations": cp.limitations, "processing_provider": cp.processing_provider,
            "user_corrected": cp.user_corrected, "created_at": cp.created_at.isoformat()}


@router.post("/color-analysis", status_code=201, tags=["cores"])
def color_analysis(body: ColorSamples, user: CurrentUser, db: DB):
    c = consent.require(db, user.id, "color_analysis")
    r = analyze_samples(body)
    cp = ColorProfile(user_id=user.id, result_label=r.label,
                      palette_data={"direction": r.direction, "season_approx": r.season_approx, **r.palette},
                      measurements={**r.measurements, "temperature": r.temperature, "contrast": r.contrast, "warnings": r.warnings},
                      confidence=r.confidence, limitations=r.limitations, processing_provider="amostras-no-aparelho+cielab-v1",
                      consent_id=c.id)
    db.add(cp)
    db.commit()
    db.refresh(cp)
    return _color_out(cp)


@router.get("/color-analysis/latest", tags=["cores"])
def color_latest(user: CurrentUser, db: DB):
    cp = db.scalars(select(ColorProfile).where(ColorProfile.user_id == user.id).order_by(ColorProfile.created_at.desc()).limit(1)).first()
    if cp is None:
        raise not_found("Análise de cor")
    return _color_out(cp)


@router.post("/color-analysis/{profile_id}/correct", tags=["cores"])
def color_correct(profile_id: str, body: ColorCorrectionIn, user: CurrentUser, db: DB):
    cp = db.get(ColorProfile, parse_uuid(profile_id, "Análise de cor"))
    if cp is None or cp.user_id != user.id:
        raise not_found("Análise de cor")
    temp, depth = body.direction.split("_")
    cp.palette_data = {"direction": body.direction, "season_approx": None, **palette_for_direction(body.direction)}
    cp.result_label = f"Subtom {temp} · {'cores claras e suaves' if depth == 'claro' else 'cores profundas'} (ajustado por você)"
    cp.user_corrected = True
    cp.limitations = list(LIMITATIONS)
    db.commit()
    db.refresh(cp)
    return _color_out(cp)


@router.delete("/color-analysis", status_code=204, tags=["cores"])
def color_delete(user: CurrentUser, db: DB):
    for cp in db.scalars(select(ColorProfile).where(ColorProfile.user_id == user.id)).all():
        db.delete(cp)
    audit.record(db, user.id, "color_profile_deleted")
    db.commit()


# ---------------------------------------------------------------- sizing


def _visible_charts(q):
    statuses = ["active", "stale"] + (["demo"] if get_settings().demo_mode else [])
    return q.where(SizeChart.status.in_(statuses))


@router.get("/size-charts/brands", tags=["tamanhos"])
def brands(db: DB, user: CurrentUser):  # noqa: ARG001
    rows = db.execute(_visible_charts(select(SizeChart.brand, func.count(), func.max(SizeChart.checked_at)))
                      .group_by(SizeChart.brand).order_by(SizeChart.brand)).all()
    return [{"brand": b, "charts": n, "last_checked": d.isoformat()} for b, n, d in rows]


@router.get("/size-charts", response_model=list[SizeChartOut], tags=["tamanhos"])
def charts(db: DB, user: CurrentUser, brand: str | None = None, category: str | None = None):  # noqa: ARG001
    q = _visible_charts(select(SizeChart))
    if brand:
        q = q.where(func.lower(SizeChart.brand) == brand.strip().lower())
    if category:
        q = q.where(SizeChart.category == category)
    return db.scalars(q.order_by(SizeChart.brand, SizeChart.category)).all()


@router.post("/sizing/recommend", tags=["tamanhos"])
def sizing(body: SizeRecommendIn, user: CurrentUser, db: DB):
    chart = None
    if body.size_chart_id:
        chart = db.scalar(_visible_charts(select(SizeChart).where(SizeChart.id == body.size_chart_id)))
    elif body.brand and body.category:
        q = _visible_charts(select(SizeChart).where(func.lower(SizeChart.brand) == body.brand.strip().lower(),
                                                   SizeChart.category == body.category))
        if body.line:
            q = q.where(SizeChart.line == body.line)
        found = db.scalars(q.order_by(SizeChart.checked_at.desc())).all()
        if len(found) > 1 and not body.line:
            return {"status": "escolha_a_linha", "suggested_size": None,
                    "message": "Essa marca tem mais de uma tabela para a categoria. Escolha a linha.",
                    "options": [{"id": str(c.id), "line": c.line} for c in found]}
        chart = found[0] if found else None
    if chart is None:
        return {"status": "sem_tabela", "suggested_size": None, "confidence": None,
                "message": ("Ainda não tenho uma tabela de medidas verificada para essa marca/categoria, então não vou "
                            "chutar um tamanho. Envie o link do produto ou as medidas da peça (busto, cintura, quadril "
                            "em cm) que eu comparo com as suas."),
                "product_reference": body.product_reference}
    rows = db.scalars(select(BodyMeasurement).where(BodyMeasurement.user_id == user.id)).all()
    body_cm = {r.measurement_key: float(r.value) for r in rows if r.unit == "cm"}
    fit = body.fit_preference
    if fit is None:
        sp = db.scalar(select(StyleProfile).where(StyleProfile.user_id == user.id))
        fit = sp.preferred_fit[0] if sp and sp.preferred_fit else None
    info = ChartInfo(id=str(chart.id), brand=chart.brand, category=chart.category, line=chart.line,
                     measurement_basis=chart.measurement_basis, unit=chart.unit, source_url=chart.source_url,
                     source_type=chart.source_type, checked_at=chart.checked_at, status=chart.status,
                     data=ChartData.model_validate(chart.chart_data))
    result = recommend_size(info, body_cm, fit, date.today())
    source = {"brand": chart.brand, "category": chart.category, "line": chart.line, "url": chart.source_url,
              "source_type": chart.source_type, "checked_at": chart.checked_at.isoformat(),
              "measurement_basis": chart.measurement_basis, "status": chart.status}
    out = {**result.to_dict(), "chart": source, "fit_preference": fit}
    db.add(SizeRecommendation(user_id=user.id, size_chart_id=chart.id, product_reference=body.product_reference,
                              input_measurements_snapshot=result.measurements_used, suggested_size=result.suggested_size,
                              explanation={"reasons": result.reasons, "caveats": result.caveats, "status": result.status},
                              confidence=result.confidence))
    db.commit()
    return out


# ---------------------------------------------------------------- weather


@router.get("/weather", tags=["clima"])
def weather(user: CurrentUser, p: ProvidersDep, city_code: str | None = None,
            lat: float | None = Query(None, ge=-90, le=90), lon: float | None = Query(None, ge=-180, le=180)):
    if not p.weather.enabled:
        return {"status": "not_configured", "weather": None, "message": "Clima não configurado: os looks não serão ajustados à temperatura."}
    try:
        if lat is not None and lon is not None:
            w = p.weather.for_coordinates(lat, lon)
        elif city_code or user.city_code:
            w = p.weather.for_city(city_code or user.city_code)
        else:
            return {"status": "no_location", "weather": None, "message": "Escolha sua cidade para ajustar os looks ao clima."}
    except WeatherProviderError:
        return {"status": "unavailable", "weather": None, "message": "Clima indisponível agora; o look não está ajustado à temperatura."}
    return {"status": "ok", "weather": w.to_dict(), "message": None}


# ---------------------------------------------------------------- privacy


@router.get("/privacy/export", tags=["privacidade"])
def export(user: CurrentUser, db: DB, p: ProvidersDep):
    return privacy.export(db, p, user)


@router.post("/privacy/delete-account", tags=["privacidade"])
def delete_account(body: dict, user: CurrentUser, db: DB, p: ProvidersDep):
    if body.get("confirm") != "EXCLUIR":
        raise AppError(422, "confirmation_required", "Para excluir a conta, envie confirm = \"EXCLUIR\".")
    return privacy.delete_account(db, p, user)


@router.delete("/privacy/photos/{photo_id}", status_code=204, tags=["privacidade"])
def delete_photo(photo_id: str, user: CurrentUser, db: DB, p: ProvidersDep):
    if not privacy.delete_photo(db, p, user, parse_uuid(photo_id, "Foto")):
        raise not_found("Foto")
