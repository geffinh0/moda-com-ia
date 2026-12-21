"""Stylist chat.

Intent and occasion are detected by deterministic pt-BR rules (the 1.5B model scored 0/5
on this task in docs/research/QWEN_BENCHMARK.md). Looks always come from the outfit
engine over the user's real wardrobe. The language model, when configured and consented,
only phrases the reply from structured facts; its output is grounding-checked and falls
back to deterministic text. The assistant never claims memory beyond what is stored.
"""

from __future__ import annotations

import logging
import re
import time
import unicodedata
import uuid
from datetime import date, timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.domain import CATEGORIES, OCCASIONS
from app.models import AIInteraction, ColorProfile, StyleProfile, StylistConversation, StylistMessage, User, WardrobeItem
from app.providers.language import ChatMessage, LanguageProviderError
from app.providers.registry import Providers
from app.schemas import LocationIn
from app.services import consent, insights
from app.services import outfits as outfit_svc

log = logging.getLogger("stylist")


def _norm(s: str) -> str:
    return "".join(c for c in unicodedata.normalize("NFD", s.lower()) if unicodedata.category(c) != "Mn")


OCCASION_KEYWORDS = [
    ("reuniao_importante", ["reuniao importante", "entrevista", "apresentacao", "cliente importante"]),
    ("evento_formal", ["casamento", "formatura", "black tie", "evento formal", "gala", "batizado"]),
    ("trabalho", ["reuniao", "trabalho", "escritorio", "expediente"]),
    ("festa", ["festa", "balada", "aniversario", "show", "happy hour", "bar"]),
    ("encontro", ["encontro", "date", "jantar romantico", "primeiro encontro"]),
    ("academia", ["academia", "treino", "corrida", "yoga", "pilates"]),
    ("viagem", ["viagem", "viajar", "aeroporto", "voo"]),
    ("casa", ["em casa", "home office", "ficar em casa"]),
    ("casual", ["fim de semana", "passeio", "dia a dia", "mercado", "casual", "shopping"]),
]

INTENT_PATTERNS = [
    ("elegante", [r"elegante", r"arrumad", r"sofisticad", r"chique", r"mais social"]),
    ("lacunas", [r"falt(a|ando)", r"(?<!sem )comprar", r"lacuna", r"investir em", r"preciso ter"]),
    ("combinar_peca", [r"combina", r"como (eu )?uso", r"maneiras", r"jeitos", r"com o que", r"formas de usar"]),
    ("sugerir_look", [r"o que (eu )?(posso )?vest", r"vestir", r"\blook\b", r"usar (hoje|amanha)", r"roupa para", r"me ajuda"]),
]


def detect(text: str) -> tuple[str, str | None]:
    t = _norm(text)
    occasion = next((occ for occ, kws in OCCASION_KEYWORDS if any(k in t for k in kws)), None)
    intent = next((name for name, pats in INTENT_PATTERNS if any(re.search(p, t) for p in pats)), None)
    if intent is None and occasion:
        intent = "sugerir_look"
    return intent or "duvida_geral", occasion


def find_referenced_item(text: str, items: list[WardrobeItem]) -> tuple[WardrobeItem | None, list[WardrobeItem]]:
    t = _norm(text)
    by_name = [i for i in items if _norm(i.name) in t]
    if len(by_name) == 1:
        return by_name[0], []
    words = set(re.findall(r"[a-z]+", t))
    by_sub = [i for i in items if i.subcategory and _norm(i.subcategory) in words]
    if len(by_sub) == 1:
        return by_sub[0], []
    return None, by_name or by_sub


def _context_summary(db: Session, user: User, items: list[WardrobeItem], weather_label: str | None) -> dict:
    sp = db.scalar(select(StyleProfile).where(StyleProfile.user_id == user.id))
    cp = db.scalars(select(ColorProfile).where(ColorProfile.user_id == user.id).order_by(ColorProfile.created_at.desc()).limit(1)).first()
    return {
        "perfil_de_estilo": bool(sp and (sp.preferred_style_tags or sp.common_occasions or sp.preferred_fit)),
        "pecas_consideradas": len([i for i in items if i.archived_at is None]),
        "pecas_disponiveis": len([i for i in items if i.archived_at is None and i.laundry_status == "clean"]),
        "clima": weather_label,
        "paleta_de_cores": cp.result_label if cp else None,
        "medidas": False,
    }


def _wardrobe_digest(items: list[WardrobeItem], limit: int = 40) -> str:
    lines = []
    for i in [x for x in items if x.archived_at is None][:limit]:
        colors = "/".join(i.dominant_colors) or "cor não informada"
        lines.append(f"- {i.name} ({CATEGORIES[i.category].lower()}, {colors}, formalidade {i.formality}/5)")
    return "\n".join(lines) or "(guarda-roupa vazio)"


def _llm_phrase(db: Session, providers: Providers, user: User, system: str, prompt: str, allowed_names: set[str],
                all_names: set[str], required_names: set[str] | None = None) -> tuple[str | None, str]:
    lp = providers.language
    c = consent.latest(db, user.id, "ai_text_processing")
    if not lp.available() or c is None or not c.granted:
        return None, "regras"
    t0 = time.perf_counter()
    try:
        res = lp.chat([ChatMessage("system", system), ChatMessage("user", prompt)], max_tokens=260, temperature=0.4)
        text = res.text.strip()
        low = _norm(text)
        foreign = [n for n in all_names - allowed_names if len(n) > 5 and _norm(n) in low]
        if foreign or len(text) < 15:
            raise LanguageProviderError("resposta sem aterramento")
        omitted = [n for n in (required_names or set()) if _norm(n) not in low]
        if omitted:  # observed with Qwen2.5-1.5B: it dropped the top of the look
            raise LanguageProviderError("resposta omitiu peças do look")
        db.add(AIInteraction(user_id=user.id, task_type="stylist_chat", provider=lp.name, model=lp.model,
                             latency_ms=res.latency_ms, status="ok", token_usage=res.usage or None))
        return text[:1500], f"ia:{lp.model}"
    except LanguageProviderError as exc:
        log.info("llm fallback: %s", exc)
        db.add(AIInteraction(user_id=user.id, task_type="stylist_chat", provider=lp.name, model=lp.model,
                             latency_ms=int((time.perf_counter() - t0) * 1000), status="failed"))
        return None, "regras (IA indisponível)"


SYSTEM = ("Você é o stylist pessoal do app. Fale em português do Brasil, com respeito e sem julgar corpos. "
          "Use apenas as peças e fatos fornecidos. Nunca invente peças, marcas, preços, estoque, clima ou tamanhos. "
          "Se faltar informação, diga o que falta. Responda em no máximo 4 frases.")


def chat(db: Session, providers: Providers, user: User, message: str, conversation_id: uuid.UUID | None,
         location: LocationIn | None) -> tuple[StylistConversation, StylistMessage, list]:
    if conversation_id:
        conv = db.get(StylistConversation, conversation_id)
        if conv is None or conv.user_id != user.id:
            from app.errors import not_found

            raise not_found("Conversa")
    else:
        conv = StylistConversation(user_id=user.id, title=message[:60])
        db.add(conv)
        db.flush()
    db.add(StylistMessage(user_id=user.id, conversation_id=conv.id, role="user", content=message))
    items = list(db.scalars(select(WardrobeItem).where(WardrobeItem.user_id == user.id)).all())
    intent, occasion = detect(message)
    t = _norm(message)
    for_date = date.today() + timedelta(days=1) if "amanha" in t else date.today()
    outfits: list = []
    weather_label = None
    names_all = {i.name for i in items}

    if not [i for i in items if i.archived_at is None]:
        reply, generated = ("Ainda não há peças no seu guarda-roupa, então eu estaria só chutando. Cadastre algumas peças "
                            "(pode ser sem foto) e eu monto looks com o que você realmente tem."), "regras"
    elif intent in ("sugerir_look", "elegante", "combinar_peca"):
        required = None
        if intent == "combinar_peca":
            required, ambiguous = find_referenced_item(message, items)
            if required is None:
                options = ", ".join(i.name for i in ambiguous[:5]) if ambiguous else ""
                reply = ("Qual peça você quer combinar? " + (f"Encontrei: {options}." if options else
                         "Diga o nome dela como está no seu guarda-roupa, ou abra a peça e toque em “Montar look com ela”."))
                msg = StylistMessage(user_id=user.id, conversation_id=conv.id, role="assistant", content=reply,
                                     context_used=_context_summary(db, user, items, None), generated_by="regras")
                db.add(msg)
                db.commit()
                return conv, msg, []
        occ = occasion or ("reuniao_importante" if intent == "elegante" else "casual")
        if intent == "elegante" and occasion in (None, "casual"):
            occ = "trabalho"
        limit = 3 if intent == "combinar_peca" else 2
        outfits, weather, wstatus, _excl, _w, msg_text, missing = outfit_svc.recommend(
            db, providers, user, occasion=occ, location=location, exclude_outfit_ids=[], required_item_id=required.id if required else None,
            limit=limit, for_date=for_date)
        weather_label = f"{weather.location_label}: {round(weather.temperature_c)} °C, {weather.condition_label.lower()}" if weather else None
        if not outfits:
            reply, generated = msg_text or "Não consegui montar um look com as peças disponíveis.", "regras"
        else:
            parts = []
            if required:
                parts.append(f"Separei {len(outfits)} jeito(s) de usar {required.name}.")
            else:
                parts.append(f"Para {OCCASIONS[occ]['label'].lower()}, montei {len(outfits)} opção(ões) com peças suas.")
            first = outfits[0].recommendation_reason
            parts.append(first["por_que_funciona"][0])
            parts.append(first["condicoes"][0] if weather else "Não tenho dados de clima agora, então não ajustei à temperatura.")
            if first.get("faltando"):
                parts.append(first["faltando"][0]["message"])
            reply = " ".join(parts)
            allowed = {oi.item.name for o in outfits for oi in o.items}
            facts = "\n".join(f"Look {n + 1}: " + ", ".join(oi.item.name for oi in o.items) + ". " +
                              " ".join(o.recommendation_reason["por_que_funciona"][:2]) for n, o in enumerate(outfits))
            ai_text, generated = _llm_phrase(db, providers, user, SYSTEM,
                                             f"Pergunta: {message}\nLooks montados pelo app:\n{facts}\n"
                                             f"Clima: {weather_label or 'indisponível'}\n"
                                             "Escreva a resposta citando pelo nome TODAS as peças do Look 1.", allowed, names_all,
                                             {oi.item.name for oi in outfits[0].items if oi.role != "bag"})
            reply = ai_text or reply
            if ai_text is None:
                generated = generated if generated != "regras" else "regras"
    elif intent == "lacunas":
        data = insights.wardrobe_insights(db, user.id)
        if data["gaps"]:
            tops = "; ".join(f"{g['title']} — {g['why']}" for g in data["gaps"][:3])
            reply = f"Olhando suas {data['total_items']} peças: {tops} Antes de comprar, veja se alguma peça parada resolve."
        else:
            reply = (f"Com {data['total_items']} peças você já cobre o básico. Em vez de comprar, experimente as "
                     f"{len(data['underused'])} peças pouco usadas que encontrei.")
        generated = "regras"
    else:
        ai_text, generated = _llm_phrase(
            db, providers, user, SYSTEM,
            f"Guarda-roupa do usuário:\n{_wardrobe_digest(items)}\nPergunta: {message}\n"
            "Responda usando só essas peças quando citar roupas.", set(names_all), names_all)
        reply = ai_text or ("Posso montar looks para uma ocasião (ex.: “o que vestir na reunião de amanhã?”), mostrar "
                            "jeitos de usar uma peça (“como uso a camisa branca?”) ou apontar o que falta no seu "
                            "guarda-roupa. Para conversas abertas, o modelo de linguagem precisa estar ativo e com seu consentimento.")
    msg = StylistMessage(user_id=user.id, conversation_id=conv.id, role="assistant", content=reply,
                         context_used={**_context_summary(db, user, items, weather_label), "intencao": intent,
                                       "ocasiao": occasion},
                         outfit_ids=[o.id for o in outfits], generated_by=generated)
    db.add(msg)
    db.commit()
    return conv, msg, outfits
