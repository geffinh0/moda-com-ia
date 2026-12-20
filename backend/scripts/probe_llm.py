"""Probe and benchmark an LLM endpoint (the Qwen VPS or a local llama.cpp server).

Usage (from backend/):
    LLM_BASE_URL=https://minha-vps:8443 LLM_API_KEY=... python -m scripts.probe_llm --runs 10

Prints: detected runtime, model info, chat latency, structured-output validity rate,
and a small concurrency test. Never prints the API key. Output is meant to be pasted
into docs/research/QWEN_BENCHMARK.md.
"""

from __future__ import annotations

import argparse
import json
import os
import statistics
import time
from concurrent.futures import ThreadPoolExecutor
from typing import Literal

import httpx
from pydantic import BaseModel, Field

from app.providers.language import ChatMessage, LanguageProviderError, OpenAICompatibleLanguageProvider


class Explanation(BaseModel):
    resumo: str = Field(min_length=10, max_length=400)
    por_que_funciona: list[str] = Field(min_length=1, max_length=4)
    troca_sugerida: str = Field(max_length=200)


class Intent(BaseModel):
    intencao: Literal["sugerir_look", "combinar_peca", "lacunas", "duvida_geral"]
    ocasiao: Literal["trabalho", "casual", "festa", "evento_formal", "academia", "encontro", "nenhuma"]


LOOK = {
    "ocasiao": "trabalho (reunião)",
    "clima": "18 °C, nublado, 30% de chance de chuva",
    "pecas": [
        {"papel": "parte de cima", "nome": "Camisa de linho branca", "cor": "branco"},
        {"papel": "parte de baixo", "nome": "Calça de alfaiataria azul-marinho", "cor": "azul-marinho"},
        {"papel": "calçado", "nome": "Mocassim caramelo", "cor": "caramelo"},
        {"papel": "camada", "nome": "Blazer cinza", "cor": "cinza"},
    ],
    "sinais": ["formalidade adequada à reunião", "camada para 18 °C", "neutros com um ponto quente"],
}

SYSTEM = (
    "Você é um stylist pessoal brasileiro. Responda em português do Brasil, de forma breve e respeitosa. "
    "Use SOMENTE as peças fornecidas; nunca invente peças, marcas ou dados de clima."
)

INTENT_PROMPTS = [
    ("Tenho uma reunião amanhã. O que posso vestir?", "sugerir_look", "trabalho"),
    ("Como uso essa camisa de três maneiras?", "combinar_peca", "nenhuma"),
    ("O que está faltando no meu guarda-roupa?", "lacunas", "nenhuma"),
    ("Vou num casamento sábado à noite, me ajuda?", "sugerir_look", "evento_formal"),
    ("Essa saia combina com o que eu já tenho?", "combinar_peca", "nenhuma"),
]


def detect_runtime(base_url: str, api_key: str) -> dict:
    headers = {"Authorization": f"Bearer {api_key}"} if api_key else {}
    out: dict = {"runtime": "desconhecido"}
    with httpx.Client(base_url=base_url.rstrip("/"), headers=headers, timeout=10) as c:
        def get(path):
            try:
                r = c.get(path)
                return r.status_code, (r.json() if "json" in r.headers.get("content-type", "") else None)
            except Exception as exc:  # noqa: BLE001
                return None, str(type(exc).__name__)

        code, body = get("/api/version")
        if code == 200 and isinstance(body, dict) and "version" in body:
            out.update(runtime="ollama", version=body["version"])
            return out
        code, body = get("/props")
        if code == 200 and isinstance(body, dict) and ("build_info" in body or "model_path" in body):
            out.update(runtime="llama.cpp", build=body.get("build_info"), model_path=body.get("model_path"),
                       n_ctx=(body.get("default_generation_settings") or {}).get("n_ctx"))
            return out
        code, body = get("/v1/models")
        if code == 200 and isinstance(body, dict):
            owners = {m.get("owned_by") for m in body.get("data", [])}
            out.update(runtime="vllm" if "vllm" in owners else "openai-compatível",
                       models=[m.get("id") for m in body.get("data", [])])
        else:
            out["v1_models_status"] = code
        noauth = httpx.get(base_url.rstrip("/") + "/v1/models", timeout=10).status_code
        out["v1_models_sem_token"] = noauth
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--runs", type=int, default=10)
    args = ap.parse_args()
    base = os.environ["LLM_BASE_URL"]
    key = os.environ.get("LLM_API_KEY", "")
    model = os.environ.get("LLM_MODEL", "qwen2.5-1.5b-instruct")

    print("## Detecção\n", json.dumps(detect_runtime(base, key), ensure_ascii=False, indent=2))
    p = OpenAICompatibleLanguageProvider(base, key, model, timeout=120, max_retries=0)

    # 1) explanation JSON validity
    lat, ok, failures, sample = [], 0, [], None
    for i in range(args.runs):
        msgs = [ChatMessage("system", SYSTEM),
                ChatMessage("user", "Explique por que este look funciona, em JSON.\n" + json.dumps(LOOK, ensure_ascii=False))]
        t = time.perf_counter()
        try:
            parsed, _ = p.structured(msgs, Explanation, max_tokens=300, temperature=0.3)
            ok += 1
            sample = sample or parsed.model_dump()
            mentioned_unknown = [w for w in ("jaqueta", "tênis", "vestido", "bolsa") if w in json.dumps(parsed.model_dump(), ensure_ascii=False).lower()]
            if mentioned_unknown:
                failures.append(f"run {i}: citou peça inexistente {mentioned_unknown}")
        except LanguageProviderError as exc:
            failures.append(f"run {i}: {exc}")
        lat.append((time.perf_counter() - t) * 1000)
    print(f"\n## Explicação estruturada: {ok}/{args.runs} válidas no schema")
    print(f"latência ms: mediana {statistics.median(lat):.0f}, p90 {sorted(lat)[int(0.9 * (len(lat) - 1))]:.0f}, máx {max(lat):.0f}")
    print("falhas/alertas:", failures or "nenhuma")
    print("exemplo:", json.dumps(sample, ensure_ascii=False, indent=2))

    # 2) intent classification accuracy
    correct = 0
    for text, want_i, want_o in INTENT_PROMPTS:
        msgs = [ChatMessage("system", "Classifique a mensagem do usuário. Responda só JSON."), ChatMessage("user", text)]
        try:
            parsed, _ = p.structured(msgs, Intent, max_tokens=60, temperature=0.0)
            hit = parsed.intencao == want_i and parsed.ocasiao == want_o
            correct += hit
            print(f"- {text!r} -> {parsed.intencao}/{parsed.ocasiao} {'OK' if hit else 'ERRO (esperado ' + want_i + '/' + want_o + ')'}")
        except LanguageProviderError as exc:
            print(f"- {text!r} -> falha {exc}")
    print(f"\n## Classificação de intenção: {correct}/{len(INTENT_PROMPTS)} corretas")

    # 3) free chat latency
    t = time.perf_counter()
    r = p.chat([ChatMessage("system", SYSTEM), ChatMessage("user", "Dê uma dica curta para usar uma camisa branca no fim de semana.")], max_tokens=150)
    print(f"\n## Chat livre: {(time.perf_counter() - t) * 1000:.0f} ms, uso {r.usage}\n{r.text}")

    # 4) concurrency
    def one(_):
        s = time.perf_counter()
        p.chat([ChatMessage("user", "Diga 'ok' em uma palavra.")], max_tokens=5)
        return (time.perf_counter() - s) * 1000
    with ThreadPoolExecutor(4) as ex:
        t = time.perf_counter()
        res = list(ex.map(one, range(4)))
    print(f"\n## Concorrência (4 simultâneas): total {(time.perf_counter() - t) * 1000:.0f} ms, individuais {[round(x) for x in res]}")


if __name__ == "__main__":
    main()
