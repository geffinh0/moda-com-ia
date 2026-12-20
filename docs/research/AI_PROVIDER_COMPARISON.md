# Comparação de provedores de IA, clima e imagem

Acesso: **2026-12-20**. Itens marcados *(não verificado)* vieram só de trechos de busca, porque o host oficial estava bloqueado pela rede da sessão.

## 1. Modelo de linguagem — Qwen2.5-1.5B-Instruct (o da VPS)

Fato verificado (https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct, `generation_config.json`):
- Licença **Apache-2.0** (uso comercial permitido). 1,54 B parâmetros, 28 camadas, GQA.
- Contexto 32.768 tokens; geração até 8.192.
- Português listado entre os 29+ idiomas (sem benchmark pt-BR publicado).
- GGUF oficial: https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF (Q4_K_M = 1,12 GB).
- Sampling padrão: temperature 0.7, top_p 0.8, top_k 20, repetition_penalty 1.1.

Benchmark local do mesmo GGUF: ver `docs/research/QWEN_BENCHMARK.md` (resultados medidos nesta sessão, CPU de 4 núcleos — **não é a VPS**).

**Decisão:** o LLM só redige texto curto (explicações, respostas do chat) sobre dados já estruturados. Combinação de peças, tamanho e cor são determinísticos. Saída JSON sempre com decodificação restrita por schema + validação Pydantic + fallback determinístico.

## 2. Runtimes e detecção

| Runtime | JSON estruturado | Como detectar | Autenticação |
|---|---|---|---|
| Ollama | `format: <schema>` em `/api/chat`; `/v1/chat/completions` aceita `response_format` | `GET /api/version` | **nenhuma nativa** — exige reverse proxy com token |
| llama.cpp server | `response_format: {type: json_schema, json_schema:{schema}}` | `GET /props` (tem `build_info`); `/health` é público | `--api-key` / `LLAMA_API_KEY` (Bearer) |
| vLLM | `response_format` json_schema (campos `guided_*` removidos na v0.12) | `GET /version`, `/v1/models` com `owned_by: vllm` | `--api-key` protege só `/v1`… |
| HF TGI | `grammar` | `/info` *(não verificado)* | em modo de manutenção |

Fontes: https://raw.githubusercontent.com/ollama/ollama/main/docs/api.md · https://raw.githubusercontent.com/ggml-org/llama.cpp/master/tools/server/README.md · https://raw.githubusercontent.com/vllm-project/vllm/main/docs/features/structured_outputs.md · https://raw.githubusercontent.com/vllm-project/vllm/main/docs/usage/security.md

**Decisão:** um único adapter OpenAI-compatível (`/v1/chat/completions`) cobre os três; `scripts/probe_llm.py` detecta qual runtime está na VPS. A VPS deve ficar atrás de reverse proxy com token e allowlist de IP; só o backend chama o modelo.

## 3. Visão (atributos de peças) — fase posterior

| Modelo | Licença | Observação |
|---|---|---|
| Qwen2.5-VL-3B | **Qwen Research License — não comercial** | **evitar** |
| Qwen2.5-VL-7B | Apache-2.0 | exige GPU na prática |
| Qwen3-VL-2B-Instruct (+ GGUF oficial) | Apache-2.0 | candidato self-hosted em CPU |
| SmolVLM2 2.2B / 500M | Apache-2.0 | muito leve |
| Moondream2 | Apache-2.0 (moondream3-preview: "other") | verificar versão |
| Florence-2 | MIT | caption/detecção, não chat |
| Claude Haiku 5.5 (API) | comercial | US$0,10/MTok entrada, US$0,50 saída; imagem 1000×1000 ≈ 1.296 tokens → ≈ **US$0,26/1.000 imagens** (estimativa; https://platform.claude.com/docs/en/about-claude/pricing) |
| GPT-5 mini / Gemini Flash | comercial | preços *(não verificados)* |

**Decisão MVP:** `HeuristicGarmentVision` local (cores dominantes por k-means em CIELAB, estimativa de estampa) + usuário confirma categoria/atributos. Nenhuma foto sai do servidor. Visão por modelo é Release 2 e exige decisão do usuário (custo e transferência internacional — LGPD/Res. ANPD 19/2024).

## 4. Remoção de fundo

| Opção | Custo | Privacidade |
|---|---|---|
| rembg + BiRefNet-lite / ISNet (local) | US$0/imagem; só CPU | foto não sai do servidor |
| Photoroom API | US$0,02/imagem *(não verificado)* | terceiro; retenção não verificada |
| remove.bg API | ~US$0,10–0,90/imagem *(não verificado)* | apaga após processamento (página de ajuda) |
| Clipdrop | preço não público desde 06/2026 | — |

**Decisão:** adapter `BackgroundRemovalProvider` com `none` (padrão) e `rembg` local opcional, bloqueando modelos `bria-*`. Com 30 fotos/usuário/mês, a remoção via API custaria ≈ US$600 por 1.000 usuários — o custo dominante; por isso local.

## 5. Clima

| Provedor | Grátis comercial? | Condições |
|---|---|---|
| **MET Norway Locationforecast** | **sim** (NLOD + CC BY 4.0) | User-Agent identificável obrigatório; ≤20 req/s; cache **mínimo 3 h** fora da região nórdica (revisão 2026-11-05); crédito "Data from MET Norway" |
| Open-Meteo | **não** no plano grátis | Standard US$29/mês (1M chamadas) *(blog oficial; página de preços não verificada)* |
| OpenWeatherMap One Call 3.0 | 1.000 chamadas/dia grátis | exige cartão |
| WeatherAPI / Tomorrow.io | termos conflitantes | — |
| INMET | termos não verificados | — |

Fontes: https://api.met.no/doc/TermsOfService · https://docs.api.met.no/doc/FAQ · https://open-meteo.com/en/terms · https://openmeteo.substack.com/p/api-subscriptions-for-commercial

**Decisão:** `MetNorwayWeather` como padrão gratuito comercial (cache 3 h, coordenadas arredondadas a 0,1°), `OpenMeteoWeather` implementado para o plano pago. Geocodificação: tabela local das 27 capitais (`backend/app/data/br_cities.json`) — sem Nominatim (limite 1 req/s global).

⚠ Os hosts `api.met.no` e `api.open-meteo.com` estão bloqueados nesta sessão; os adapters são testados com respostas HTTP simuladas no formato documentado até a rede ser liberada.

## 6. Custo estimado por 1.000 usuários/mês (MVP como implementado)

| Item | Custo |
|---|---|
| LLM | custo fixo da VPS existente |
| Clima (MET Norway) | US$0 |
| Visão/remoção de fundo | US$0 (local, CPU) |
| Postgres + storage | depende do host (não pesquisado) |

Nenhuma API paga é ativada por padrão.
