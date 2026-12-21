"""API integration tests against PostgreSQL (journeys from docs/UX_FLOWS.md)."""

from __future__ import annotations

import json
import uuid
from datetime import date, timedelta

import httpx
import pytest
from sqlalchemy import text

from app.providers.language import GenerationResult, LanguageProviderError
from app.providers.weather import MetNorwayWeather, WeatherService
from tests.conftest import BASIC_WARDROBE, add_wardrobe, auth_headers, png_bytes, register

API = "/api/v1"


# ------------------------------------------------------------------ auth


def test_register_login_refresh_rotation_and_reuse_detection(client):
    tokens = register(client)
    assert client.get(f"{API}/me", headers=auth_headers(tokens)).json()["email"] == "ana@example.com"
    r = client.post(f"{API}/auth/login", json={"email": "ANA@example.com", "password": "SenhaForte123"})
    assert r.status_code == 200
    r1 = client.post(f"{API}/auth/refresh", json={"refresh_token": tokens["refresh_token"]})
    assert r1.status_code == 200
    # Reusing the rotated token revokes the family (including the new one).
    reuse = client.post(f"{API}/auth/refresh", json={"refresh_token": tokens["refresh_token"]})
    assert reuse.status_code == 401
    assert client.post(f"{API}/auth/refresh", json={"refresh_token": r1.json()["refresh_token"]}).status_code == 401


def test_auth_errors(client):
    register(client)
    assert client.post(f"{API}/auth/login", json={"email": "ana@example.com", "password": "errada"}).status_code == 401
    assert client.post(f"{API}/auth/login", json={"email": "ninguem@example.com", "password": "x"}).json()["error"]["code"] == "invalid_credentials"
    dup = client.post(f"{API}/auth/register", json={"email": "ana@example.com", "password": "SenhaForte123", "accept_terms": True, "accept_privacy": True})
    assert dup.status_code == 409
    weak = client.post(f"{API}/auth/register", json={"email": "c@example.com", "password": "fraca", "accept_terms": True, "accept_privacy": True})
    assert weak.status_code == 422 and weak.json()["error"]["code"] == "validation_error"
    no_consent = client.post(f"{API}/auth/register", json={"email": "d@example.com", "password": "SenhaForte123", "accept_terms": False, "accept_privacy": True})
    assert no_consent.status_code == 422
    assert client.get(f"{API}/me").status_code == 401
    assert client.get(f"{API}/me", headers={"Authorization": "Bearer lixo"}).status_code == 401


def test_login_rate_limited(client):
    register(client)
    codes = [client.post(f"{API}/auth/login", json={"email": "ana@example.com", "password": "errada"}).status_code for _ in range(12)]
    assert 429 in codes


# ------------------------------------------------------------------ authorization / RLS


def test_cross_user_access_is_blocked(client, user, other_user):
    items = add_wardrobe(client, user["h"], BASIC_WARDROBE[:4])
    item_id = items[0]["id"]
    h2 = other_user["h"]
    assert client.get(f"{API}/wardrobe/{item_id}", headers=h2).status_code == 404
    assert client.patch(f"{API}/wardrobe/{item_id}", json={"name": "hack"}, headers=h2).status_code == 404
    assert client.delete(f"{API}/wardrobe/{item_id}", headers=h2).status_code == 404
    assert client.get(f"{API}/wardrobe", headers=h2).json()["total"] == 0
    rec = client.post(f"{API}/outfits/recommend", json={"occasion": "casual"}, headers=user["h"]).json()
    oid = rec["outfits"][0]["id"]
    assert client.get(f"{API}/outfits/{oid}", headers=h2).status_code == 404
    assert client.post(f"{API}/outfits/{oid}/feedback", json={"feedback_type": "like"}, headers=h2).status_code == 404
    # Manual outfit with someone else's item is refused.
    bad = client.post(f"{API}/outfits", json={"items": [{"wardrobe_item_id": item_id, "role": "top"}]}, headers=h2)
    assert bad.status_code == 404


def test_rls_blocks_rows_even_without_app_filters(client, user, other_user):
    add_wardrobe(client, user["h"], BASIC_WARDROBE[:2])
    from app.db import session_factory, set_session_user

    db = session_factory()()
    try:
        set_session_user(db, None)
        assert db.execute(text("SELECT count(*) FROM wardrobe_items")).scalar() == 0  # no user bound -> nothing
        other_id = client.get(f"{API}/me", headers=other_user["h"]).json()["id"]
        set_session_user(db, uuid.UUID(other_id))
        assert db.execute(text("SELECT count(*) FROM wardrobe_items")).scalar() == 0  # another user -> nothing
        me_id = client.get(f"{API}/me", headers=user["h"]).json()["id"]
        set_session_user(db, uuid.UUID(me_id))
        assert db.execute(text("SELECT count(*) FROM wardrobe_items")).scalar() == 2
    finally:
        db.close()


# ------------------------------------------------------------------ profile


def test_style_profile_measurements_and_catalog(client, user):
    h = user["h"]
    cat = client.get(f"{API}/catalog").json()
    assert {"categories", "occasions", "colors", "measurements", "cities"} <= set(cat)
    assert len(cat["cities"]) == 27
    sp = client.put(f"{API}/me/style-profile", headers=h, json={
        "preferred_fit": ["regular", "solto"], "preferred_colors": ["azul", "verde"], "common_occasions": ["trabalho"],
        "comfort_requirements": ["sem salto"], "mark_onboarding_complete": True}).json()
    assert sp["preferred_fit"] == ["regular", "solto"] and sp["onboarding_completed_at"]
    assert client.get(f"{API}/me", headers=h).json()["onboarding_completed"] is True
    bad = client.put(f"{API}/me/style-profile", headers=h, json={"preferred_colors": ["rosa-choque-neon"]})
    assert bad.status_code == 422
    m = client.put(f"{API}/me/measurements", headers=h, json={"measurements": [
        {"key": "busto", "value": 118, "unit": "cm"}, {"key": "quadril", "value": 50, "unit": "in"},
        {"key": "peso", "value": 92, "unit": "kg"}]}).json()
    by = {x["key"]: x for x in m}
    assert by["quadril"]["value"] == 127.0 and by["quadril"]["unit"] == "cm"
    assert client.put(f"{API}/me/measurements", headers=h, json={"measurements": [{"key": "peso", "value": 92, "unit": "cm"}]}).status_code == 422
    m = client.put(f"{API}/me/measurements", headers=h, json={"measurements": [], "remove_keys": ["peso"]}).json()
    assert "peso" not in {x["key"] for x in m}
    city = client.patch(f"{API}/me/profile", headers=h, json={"city_code": "3550308"})
    assert city.json()["city_code"] == "3550308"
    assert client.patch(f"{API}/me/profile", headers=h, json={"city_code": "999"}).status_code == 422


# ------------------------------------------------------------------ wardrobe & image pipeline


def test_photo_requires_consent_then_analyze_confirm_save(client, user):
    h = user["h"]
    files = {"file": ("peca.png", png_bytes(), "image/png")}
    r = client.post(f"{API}/wardrobe/analyze-image", files=files, headers=h)
    assert r.status_code == 403 and r.json()["error"]["code"] == "consent_required"
    client.put(f"{API}/me/consents", json={"purpose": "garment_image_processing", "granted": True}, headers=h)
    r = client.post(f"{API}/wardrobe/analyze-image", files={"file": ("peca.png", png_bytes(), "image/png")}, headers=h)
    assert r.status_code == 201, r.text
    body = r.json()
    assert body["analysis"]["attributes"]["dominant_colors"]["value"][0] == "azul_marinho"
    assert "24 h" in body["retention"]
    thumb = client.get(body["thumb_url"].replace("http://localhost:8000", ""))
    assert thumb.status_code == 200 and thumb.headers["content-type"].startswith("image/")
    # User confirms (and edits) the suggestion; category is chosen by the user.
    item = client.post(f"{API}/wardrobe", headers=h, json={
        "name": "Calça marinho", "category": "bottom", "dominant_colors": ["azul_marinho"], "upload_id": body["upload_id"],
        "ai_suggestions_accepted": ["dominant_colors"]}).json()
    assert item["images"]["thumb_url"] and item["image_processing_status"] == "done"
    assert item["ai_metadata"]["accepted"] == ["dominant_colors"]
    # Upload can't be reused.
    again = client.post(f"{API}/wardrobe", headers=h, json={"name": "x", "category": "top", "upload_id": body["upload_id"]})
    assert again.status_code == 404
    # Delete photos only; item stays.
    assert client.delete(f"{API}/wardrobe/{item['id']}/photos", headers=h).status_code == 204
    after = client.get(f"{API}/wardrobe/{item['id']}", headers=h).json()
    assert after["images"]["thumb_url"] is None
    assert client.get(body["thumb_url"].replace("http://localhost:8000", "")).status_code == 404


def test_invalid_upload_and_tampered_media_url(client, user):
    h = user["h"]
    client.put(f"{API}/me/consents", json={"purpose": "garment_image_processing", "granted": True}, headers=h)
    r = client.post(f"{API}/wardrobe/analyze-image", files={"file": ("x.png", b"%PDF-1.4 not an image", "image/png")}, headers=h)
    assert r.status_code == 422 and r.json()["error"]["code"] == "invalid_image"
    ok = client.post(f"{API}/wardrobe/analyze-image", files={"file": ("p.png", png_bytes(), "image/png")}, headers=h).json()
    url = ok["thumb_url"].replace("http://localhost:8000", "")
    tampered = url.replace("sig=", "sig=0")
    assert client.get(tampered).status_code == 403
    assert client.get(url.split("?")[0] + "?exp=1&sig=abc").status_code == 403


def test_manual_entry_works_without_any_ai(client, user, app):
    app.state.providers.vision = None
    items = add_wardrobe(client, user["h"], BASIC_WARDROBE)
    assert len(items) == 7


def test_wardrobe_filters_sort_pagination_and_states(client, user):
    h = user["h"]
    items = add_wardrobe(client, h)
    first = items[0]["id"]
    client.patch(f"{API}/wardrobe/{first}", json={"laundry_status": "dirty", "is_favorite": True}, headers=h)
    client.patch(f"{API}/wardrobe/{items[1]['id']}", json={"archived": True}, headers=h)
    page = client.get(f"{API}/wardrobe?limit=2&offset=0&sort=name", headers=h).json()
    assert page["total"] == 6 and len(page["items"]) == 2
    assert page["items"][0]["name"] <= page["items"][1]["name"]
    assert client.get(f"{API}/wardrobe?category=shoes", headers=h).json()["total"] == 2
    assert client.get(f"{API}/wardrobe?q=jeans", headers=h).json()["total"] == 1
    assert client.get(f"{API}/wardrobe?color=caramelo", headers=h).json()["total"] == 1
    assert client.get(f"{API}/wardrobe?favorite=true", headers=h).json()["total"] == 1
    assert client.get(f"{API}/wardrobe?laundry=dirty", headers=h).json()["total"] == 1
    assert client.get(f"{API}/wardrobe?archived=true", headers=h).json()["total"] == 1
    worn = client.post(f"{API}/wardrobe/{items[2]['id']}/mark-worn", json={}, headers=h).json()
    assert worn["wear_count"] == 1 and worn["last_worn_at"] == date.today().isoformat()
    worn = client.post(f"{API}/wardrobe/{items[2]['id']}/mark-worn", json={}, headers=h).json()
    assert worn["wear_count"] == 1  # idempotent per day
    fut = client.post(f"{API}/wardrobe/{items[2]['id']}/mark-worn", json={"worn_on": (date.today() + timedelta(days=2)).isoformat()}, headers=h)
    assert fut.status_code == 422
    assert client.get(f"{API}/wardrobe?not_worn_days=30", headers=h).json()["total"] == 5
    hist = client.get(f"{API}/wardrobe/{items[2]['id']}/history", headers=h).json()
    assert hist["worn_on"] == [date.today().isoformat()]
    assert client.post(f"{API}/wardrobe", json={"name": "x", "category": "chapeu"}, headers=h).status_code == 422
    assert client.delete(f"{API}/wardrobe/{first}", headers=h).status_code == 204
    assert client.get(f"{API}/wardrobe/{first}", headers=h).status_code == 404
    assert client.get(f"{API}/wardrobe/nao-e-uuid", headers=h).status_code == 404


# ------------------------------------------------------------------ outfits


def test_recommend_save_swap_feedback_wear(client, user):
    h = user["h"]
    add_wardrobe(client, h)
    rec = client.post(f"{API}/outfits/recommend", json={"occasion": "trabalho"}, headers=h).json()
    assert rec["weather_status"] == "not_configured" and rec["weather"] is None
    o = rec["outfits"][0]
    names = {i["item"]["name"] for i in o["items"]}
    assert "Calça de alfaiataria preta" in names
    exp = o["explanation"]
    assert exp["ajustado_ao_clima"] is False and exp["todas_do_guarda_roupa"] is True and exp["por_que_funciona"]
    assert set(rec["weights"]) >= {"occasion", "weather", "color"}
    # Regenerate excludes the previous look.
    again = client.post(f"{API}/outfits/recommend", json={"occasion": "trabalho", "exclude_outfit_ids": [o["id"]], "limit": 1}, headers=h).json()
    sig = lambda x: {i["item"]["id"] for i in x["items"] if i["role"] != "bag"}  # noqa: E731
    assert sig(again["outfits"][0]) != sig(o)
    # Swap shoes.
    opts = client.get(f"{API}/outfits/{o['id']}/swap-options?role=shoes", headers=h).json()["options"]
    assert opts
    swapped = client.post(f"{API}/outfits/{o['id']}/swap-item", json={"role": "shoes", "replacement_item_id": opts[0]["item"]["id"]}, headers=h).json()
    assert any(i["item"]["id"] == opts[0]["item"]["id"] for i in swapped["items"])
    assert swapped["explanation"]["swapped_role"] == "shoes"
    bad = client.post(f"{API}/outfits/{o['id']}/swap-item", json={"role": "shoes", "replacement_item_id": str(uuid.uuid4())}, headers=h)
    assert bad.status_code == 422
    # Save, feedback, wear.
    assert client.post(f"{API}/outfits/{o['id']}/status", json={"action": "save"}, headers=h).json()["status"] == "saved"
    fb = client.post(f"{API}/outfits/{o['id']}/feedback", json={"feedback_type": "too_formal"}, headers=h)
    assert fb.status_code == 201
    assert client.post(f"{API}/outfits/{o['id']}/feedback", json={"feedback_type": "xpto"}, headers=h).status_code == 422
    worn = client.post(f"{API}/outfits/{o['id']}/status", json={"action": "wear"}, headers=h).json()
    assert worn["status"] == "worn" and all(i["item"]["wear_count"] == 1 for i in worn["items"])
    saved = client.get(f"{API}/outfits", headers=h).json()
    assert [x["id"] for x in saved] == [o["id"]]


def test_recommend_with_too_few_items_is_honest(client, user):
    add_wardrobe(client, user["h"], [BASIC_WARDROBE[5]])
    rec = client.post(f"{API}/outfits/recommend", json={"occasion": "casual"}, headers=user["h"]).json()
    assert rec["outfits"] == [] and "Cadastre" in rec["message"]


def test_dislike_rejects_and_engine_avoids_it(client, user):
    h = user["h"]
    add_wardrobe(client, h)
    o = client.post(f"{API}/outfits/recommend", json={"occasion": "casual", "limit": 1}, headers=h).json()["outfits"][0]
    client.post(f"{API}/outfits/{o['id']}/feedback", json={"feedback_type": "dislike"}, headers=h)
    assert client.get(f"{API}/outfits/{o['id']}", headers=h).json()["status"] == "rejected"
    nxt = client.post(f"{API}/outfits/recommend", json={"occasion": "casual", "limit": 1}, headers=h).json()["outfits"][0]
    assert {i["item"]["id"] for i in nxt["items"] if i["role"] != "bag"} != {i["item"]["id"] for i in o["items"] if i["role"] != "bag"}


MET_PAYLOAD = {"properties": {"timeseries": [
    {"time": "2026-12-20T12:00:00Z", "data": {"instant": {"details": {"air_temperature": 11.0}},
                                              "next_1_hours": {"summary": {"symbol_code": "lightrain"}, "details": {"precipitation_amount": 0.6}}}},
    *[{"time": f"2026-12-20T{13 + i}:00:00Z", "data": {"instant": {"details": {"air_temperature": 10.0 + i * 0.2}}}} for i in range(8)],
]}}


def _met_service(handler) -> WeatherService:
    return WeatherService(MetNorwayWeather("TesteApp/1.0 test@example.com", 2, transport=httpx.MockTransport(handler)), 30)


def test_weather_adjusted_recommendation_with_met_norway(client, user, app):
    calls = []

    def handler(request: httpx.Request):
        calls.append(request)
        return httpx.Response(200, json=MET_PAYLOAD)

    app.state.providers.weather = _met_service(handler)
    h = user["h"]
    client.patch(f"{API}/me/profile", json={"city_code": "4106902"}, headers=h)  # Curitiba
    add_wardrobe(client, h)
    rec = client.post(f"{API}/outfits/recommend", json={"occasion": "trabalho"}, headers=h).json()
    assert rec["weather_status"] == "ok"
    w = rec["weather"]
    assert w["provider"] == "met_norway" and w["location_label"] == "Curitiba - PR" and w["condition"] == "chuva_fraca"
    assert w["retrieved_at"] and w["forecast_time"] == "2026-12-20T12:00:00Z" and "MET Norway" in w["attribution"]
    assert all(any(i["role"] == "outerwear" for i in o["items"]) for o in rec["outfits"])
    assert rec["outfits"][0]["explanation"]["ajustado_ao_clima"] is True
    # User-Agent is identifying and coordinates were rounded to 0.1°.
    req = calls[0]
    assert req.headers["user-agent"].startswith("TesteApp")
    assert req.url.params["lat"] == "-25.4" and req.url.params["lon"] == "-49.3"
    # Cached: second call hits no network.
    client.post(f"{API}/outfits/recommend", json={"occasion": "casual"}, headers=h)
    assert len(calls) == 1
    coords = client.get(f"{API}/weather?lat=-23.5613&lon=-46.6565", headers=h).json()
    assert coords["weather"]["latitude"] == -23.6 and coords["weather"]["location_granularity"] == "coordenada_0.1"


def test_weather_failure_degrades_honestly(client, user, app):
    app.state.providers.weather = _met_service(lambda r: httpx.Response(503))
    h = user["h"]
    client.patch(f"{API}/me/profile", json={"city_code": "3550308"}, headers=h)
    add_wardrobe(client, h)
    rec = client.post(f"{API}/outfits/recommend", json={"occasion": "casual"}, headers=h).json()
    assert rec["weather_status"] == "unavailable" and rec["outfits"]
    assert rec["outfits"][0]["explanation"]["ajustado_ao_clima"] is False
    assert client.get(f"{API}/weather", headers=h).json()["status"] == "unavailable"

    def timeout(_):
        raise httpx.ConnectTimeout("t")

    app.state.providers.weather = _met_service(timeout)
    assert client.post(f"{API}/outfits/recommend", json={"occasion": "casual"}, headers=h).json()["weather_status"] == "unavailable"


# ------------------------------------------------------------------ AI provider (fake at the boundary)


class FakeLLM:
    name = "fake"
    model = "fake-qwen"

    def __init__(self, text=None, structured=None, fail=False):
        self._text, self._structured, self._fail = text, structured, fail

    def available(self):
        return True

    def chat(self, messages, *, max_tokens=400, temperature=0.4):
        if self._fail:
            raise LanguageProviderError("timeout")
        return GenerationResult(self._text, "fake", "fake-qwen", 5, {})

    def structured(self, messages, schema, *, max_tokens=400, temperature=0.2):
        if self._fail:
            raise LanguageProviderError("fora do schema")
        return schema.model_validate(self._structured), GenerationResult(json.dumps(self._structured), "fake", "fake-qwen", 5, {})


def test_ai_explanation_requires_consent_validates_and_falls_back(client, user, app):
    h = user["h"]
    add_wardrobe(client, h)
    o = client.post(f"{API}/outfits/recommend", json={"occasion": "trabalho", "limit": 1}, headers=h).json()["outfits"][0]
    assert client.post(f"{API}/outfits/{o['id']}/explain-ai", headers=h).status_code == 403
    client.put(f"{API}/me/consents", json={"purpose": "ai_text_processing", "granted": True}, headers=h)
    assert client.post(f"{API}/outfits/{o['id']}/explain-ai", headers=h).json()["error"]["code"] == "ai_unavailable"
    app.state.providers.language = FakeLLM(structured={"resumo": "Um look de trabalho sóbrio e confortável, com neutros que se completam.", "dica_extra": ""})
    ok = client.post(f"{API}/outfits/{o['id']}/explain-ai", headers=h)
    assert ok.status_code == 200 and ok.json()["model"] == "fake-qwen"
    in_look = {i["item"]["name"] for i in o["items"]}
    outsider = next(x["name"] for x in BASIC_WARDROBE if x["name"] not in in_look)
    app.state.providers.language = FakeLLM(structured={"resumo": f"Combine com {outsider} para arrasar no escritório hoje.", "dica_extra": ""})
    grounded = client.post(f"{API}/outfits/{o['id']}/explain-ai", headers=h)
    assert grounded.status_code == 502  # mentioned a piece outside the look -> rejected
    app.state.providers.language = FakeLLM(fail=True)
    assert client.post(f"{API}/outfits/{o['id']}/explain-ai", headers=h).status_code == 502
    kept = client.get(f"{API}/outfits/{o['id']}", headers=h).json()["explanation"]
    assert kept["source"] == "regras" and kept["por_que_funciona"]


# ------------------------------------------------------------------ stylist


def test_stylist_uses_wardrobe_and_is_honest_without_llm(client, user, app):
    h = user["h"]
    empty = client.post(f"{API}/stylist/chat", json={"message": "O que vestir amanhã?"}, headers=h).json()
    assert "Ainda não há peças" in empty["reply"]["content"] and empty["outfits"] == []
    add_wardrobe(client, h)
    r = client.post(f"{API}/stylist/chat", json={"message": "Tenho uma reunião amanhã. O que posso vestir?"}, headers=h).json()
    assert r["outfits"] and r["reply"]["context_used"]["intencao"] == "sugerir_look"
    assert r["reply"]["context_used"]["ocasiao"] == "trabalho" and r["reply"]["context_used"]["pecas_consideradas"] == 7
    assert r["reply"]["generated_by"] == "regras"
    conv = r["conversation_id"]
    combo = client.post(f"{API}/stylist/chat", json={"message": "Como uso o Jeans escuro de três maneiras?", "conversation_id": conv}, headers=h).json()
    assert all(any(i["item"]["name"] == "Jeans escuro" for i in o["items"]) for o in combo["outfits"])
    gaps = client.post(f"{API}/stylist/chat", json={"message": "O que está faltando no meu guarda-roupa?"}, headers=h).json()
    assert gaps["reply"]["context_used"]["intencao"] == "lacunas" and gaps["outfits"] == []
    general = client.post(f"{API}/stylist/chat", json={"message": "Qual a origem do tricô?"}, headers=h).json()
    assert "modelo de linguagem precisa estar ativo" in general["reply"]["content"]
    full = client.get(f"{API}/stylist/conversations/{conv}", headers=h).json()
    assert len(full["messages"]) == 4 and full["outfits"]
    # With LLM + consent, the reply is phrased by the model but grounded.
    client.put(f"{API}/me/consents", json={"purpose": "ai_text_processing", "granted": True}, headers=h)
    app.state.providers.language = FakeLLM(text="Vá de camisa e calça de alfaiataria: elegante e confortável para a reunião.")
    partial = client.post(f"{API}/stylist/chat", json={"message": "O que vestir na reunião?"}, headers=h).json()
    assert partial["reply"]["generated_by"].startswith("regras")  # omitted pieces -> deterministic fallback
    look = [i["item"]["name"] for i in partial["outfits"][0]["items"] if i["role"] != "bag"]
    app.state.providers.language = FakeLLM(text="Sugiro " + ", ".join(look) + ": elegante e confortável para a reunião.")
    ai = client.post(f"{API}/stylist/chat", json={"message": "O que vestir na reunião?"}, headers=h).json()
    assert ai["reply"]["generated_by"] == "ia:fake-qwen"
    app.state.providers.language = FakeLLM(fail=True)
    fb = client.post(f"{API}/stylist/chat", json={"message": "O que vestir na reunião?"}, headers=h).json()
    assert fb["reply"]["generated_by"].startswith("regras") and fb["outfits"]


def test_stylist_intent_rules():
    from app.services.stylist import detect

    assert detect("Tenho uma reunião amanhã. O que posso vestir?") == ("sugerir_look", "trabalho")
    assert detect("Como uso essa camisa de três maneiras?")[0] == "combinar_peca"
    assert detect("Quero um visual mais elegante sem comprar roupa.")[0] == "elegante"
    assert detect("O que está faltando no meu guarda-roupa?")[0] == "lacunas"
    assert detect("Essa peça combina com o que eu já tenho?")[0] == "combinar_peca"
    assert detect("Vou num casamento sábado") == ("sugerir_look", "evento_formal")


# ------------------------------------------------------------------ sizing


DEMO_CHART = {"key_measurements": ["busto", "cintura", "quadril"], "sizes": [
    {"label": "G1", "measurements": {"busto": {"min": 104, "max": 112}, "cintura": {"min": 86, "max": 94}, "quadril": {"min": 112, "max": 120}}},
    {"label": "G2", "measurements": {"busto": {"min": 112, "max": 120}, "cintura": {"min": 94, "max": 102}, "quadril": {"min": 120, "max": 128}}},
    {"label": "G3", "measurements": {"busto": {"min": 120, "max": 128}, "cintura": {"min": 102, "max": 110}, "quadril": {"min": 128, "max": 136}}}]}


def _insert_chart(status="active"):
    from app.db import session_factory
    from app.models import SizeChart

    db = session_factory()()
    c = SizeChart(brand="Marca Exemplo", category="vestido", line="plus", measurement_basis="body", unit="cm",
                  source_url="https://exemplo.invalid/tabela", source_type="demo" if status == "demo" else "manual_curated",
                  checked_at=date.today(), license_or_permission_note="Fixture de teste (marca fictícia).",
                  chart_data=DEMO_CHART, status=status)
    db.add(c)
    db.commit()
    cid = c.id
    db.close()
    return cid


def test_sizing_traceable_and_honest(client, user):
    h = user["h"]
    none = client.post(f"{API}/sizing/recommend", json={"brand": "Marca Inexistente", "category": "vestido"}, headers=h).json()
    assert none["status"] == "sem_tabela" and none["suggested_size"] is None
    _insert_chart()
    brands = client.get(f"{API}/size-charts/brands", headers=h).json()
    assert brands[0]["brand"] == "Marca Exemplo"
    missing = client.post(f"{API}/sizing/recommend", json={"brand": "marca exemplo", "category": "vestido"}, headers=h).json()
    assert missing["status"] == "faltam_medidas"
    client.put(f"{API}/me/measurements", headers=h, json={"measurements": [
        {"key": "busto", "value": 116, "unit": "cm"}, {"key": "cintura", "value": 98, "unit": "cm"}, {"key": "quadril", "value": 124, "unit": "cm"}]})
    r = client.post(f"{API}/sizing/recommend", json={"brand": "Marca Exemplo", "category": "vestido", "fit_preference": "regular"}, headers=h).json()
    assert r["suggested_size"] == "G2" and r["confidence"] == "alta"
    assert r["chart"]["url"] == "https://exemplo.invalid/tabela" and r["chart"]["checked_at"]
    assert r["measurements_used"] == {"busto": 116.0, "cintura": 98.0, "quadril": 124.0}
    assert any("perfeito" in c for c in r["caveats"])


def test_demo_charts_hidden_outside_demo_mode(client, user):
    _insert_chart(status="demo")
    assert client.get(f"{API}/size-charts", headers=user["h"]).json() == []


# ------------------------------------------------------------------ color


def test_color_analysis_consent_save_correct_and_feed_engine(client, user):
    h = user["h"]
    samples = {"skin": ["#F2C9A0"], "hair": "#6B4A32", "white_reference": "#F4F2EE",
               "checklist": {"natural_indirect_light": True, "no_makeup_on_samples": True, "no_filter": True}}
    assert client.post(f"{API}/color-analysis", json=samples, headers=h).status_code == 403
    client.put(f"{API}/me/consents", json={"purpose": "color_analysis", "granted": True}, headers=h)
    r = client.post(f"{API}/color-analysis", json=samples, headers=h)
    assert r.status_code == 201
    cp = r.json()
    assert cp["confidence"] in ("media", "baixa") and cp["limitations"] and cp["palette"]["destaques"]
    assert cp["processing_provider"].startswith("amostras-no-aparelho")
    fixed = client.post(f"{API}/color-analysis/{cp['id']}/correct", json={"direction": "frio_profundo"}, headers=h).json()
    assert fixed["user_corrected"] and fixed["palette"]["direction"] == "frio_profundo"
    assert client.get(f"{API}/color-analysis/latest", headers=h).json()["id"] == cp["id"]
    assert client.post(f"{API}/color-analysis", json={"skin": ["vermelho"]}, headers=h).status_code == 422
    assert client.delete(f"{API}/color-analysis", headers=h).status_code == 204
    assert client.get(f"{API}/color-analysis/latest", headers=h).status_code == 404


# ------------------------------------------------------------------ privacy


def test_export_and_delete_account(client, user, other_user):
    h = user["h"]
    client.put(f"{API}/me/consents", json={"purpose": "garment_image_processing", "granted": True}, headers=h)
    up = client.post(f"{API}/wardrobe/analyze-image", files={"file": ("p.png", png_bytes(), "image/png")}, headers=h).json()
    client.post(f"{API}/wardrobe", json={"name": "Calça", "category": "bottom", "upload_id": up["upload_id"]}, headers=h)
    add_wardrobe(client, h, BASIC_WARDROBE[:3])
    client.put(f"{API}/me/measurements", headers=h, json={"measurements": [{"key": "busto", "value": 100}]})
    data = client.get(f"{API}/privacy/export", headers=h).json()
    assert data["account"]["email"] == "ana@example.com" and "password_hash" not in data["account"]
    assert len(data["wardrobe_items"]) == 4 and data["body_measurements"][0]["measurement_key"] == "busto"
    assert data["photos"] and data["consents"]
    photo_url = data["photos"][0]["download_url"].replace("http://localhost:8000", "")
    assert client.get(photo_url).status_code == 200
    assert client.post(f"{API}/privacy/delete-account", json={}, headers=h).status_code == 422
    done = client.post(f"{API}/privacy/delete-account", json={"confirm": "EXCLUIR"}, headers=h).json()
    assert done["deleted"] and done["files_removed"] == 2
    assert client.get(photo_url).status_code == 404
    assert client.get(f"{API}/me", headers=h).status_code == 401
    assert client.post(f"{API}/auth/login", json={"email": "ana@example.com", "password": "SenhaForte123"}).status_code == 401
    assert client.get(f"{API}/me", headers=other_user["h"]).status_code == 200  # other accounts untouched


def test_health_and_security_headers(client):
    r = client.get("/health")
    assert r.status_code == 200 and r.json()["database"] is True
    assert r.headers["x-content-type-options"] == "nosniff" and r.headers["x-request-id"]


@pytest.mark.parametrize("path", ["/api/v1/wardrobe", "/api/v1/outfits", "/api/v1/me/measurements", "/api/v1/privacy/export"])
def test_protected_endpoints_require_auth(client, path):
    assert client.get(path).status_code == 401


def test_health_reports_rls_effective_for_app_role(client):
    r = client.get("/health")
    assert r.status_code == 200
    # The test role is NOSUPERUSER NOBYPASSRLS, so policies really apply.
    assert r.json()["row_level_security_effective"] is True
