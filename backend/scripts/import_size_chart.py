"""Import a curated size chart (JSON) with mandatory provenance.

    python -m scripts.import_size_chart data/size_charts/minha_marca_vestido.json

Required JSON keys: brand, category, measurement_basis (body|garment), unit (cm|in),
source_url, source_type (official_site|brand_provided|partner_feed|manual_curated),
checked_at (YYYY-MM-DD), license_or_permission_note, chart_data {key_measurements, sizes}.
Never invent a chart and never scrape a site against its terms (docs/AI_PIPELINE.md#tamanhos).
"""

from __future__ import annotations

import json
import sys
from datetime import date
from pathlib import Path

from pydantic import BaseModel, Field, HttpUrl

from app.db import session_factory
from app.models import SizeChart
from app.services.sizing import ChartData


class ChartFile(BaseModel):
    brand: str = Field(min_length=1, max_length=80)
    country: str = "BR"
    category: str = Field(min_length=1, max_length=40)
    line: str | None = None
    measurement_basis: str = Field(pattern="^(body|garment)$")
    unit: str = Field(pattern="^(cm|in)$")
    source_url: HttpUrl
    source_type: str = Field(pattern="^(official_site|brand_provided|partner_feed|manual_curated)$")
    checked_at: date
    license_or_permission_note: str = Field(min_length=10, max_length=500)
    chart_data: ChartData


def main(path: str) -> None:
    spec = ChartFile.model_validate(json.loads(Path(path).read_text(encoding="utf-8")))
    if (date.today() - spec.checked_at).days > 365:
        print("AVISO: tabela conferida há mais de 1 ano; será marcada como 'stale'.")
    db = session_factory()()
    chart = SizeChart(**spec.model_dump(exclude={"source_url", "chart_data"}), source_url=str(spec.source_url),
                      chart_data=spec.chart_data.model_dump(),
                      status="stale" if (date.today() - spec.checked_at).days > 365 else "active")
    db.add(chart)
    db.commit()
    print(f"Importada: {chart.brand} / {chart.category} ({len(spec.chart_data.sizes)} tamanhos) id={chart.id}")


if __name__ == "__main__":
    main(sys.argv[1])
