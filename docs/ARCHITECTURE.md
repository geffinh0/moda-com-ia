# Arquitetura

```
┌──────────────────────────┐        HTTPS (JWT)        ┌───────────────────────────────────────────┐
│ App Flutter              │ ────────────────────────▶ │ API FastAPI  (/api/v1)                    │
│ Android · iOS · Web      │ ◀──────────────────────── │  routers → serviços de domínio            │
│ Riverpod · go_router     │   JSON + URLs assinadas   │  ├─ motor de looks (determinístico)       │
│ dio · secure storage     │                           │  ├─ cor · tamanhos · insights · stylist   │
│ selfie → amostras (hex)  │                           │  └─ privacidade · consentimento · auditoria│
└──────────────────────────┘                           │  provedores plugáveis (registry)          │
                                                       │  ├─ linguagem ──▶ Qwen (VPS) OpenAI-compat.│
                                                       │  ├─ clima ──────▶ MET Norway / Open-Meteo  │
                                                       │  ├─ visão (heurística local, sem rede)    │
                                                       │  ├─ recorte (nenhum / rembg local)        │
                                                       │  └─ armazenamento (local → objeto)        │
                                                       └───────────────┬───────────────────────────┘
                                                                       │ SQLAlchemy + RLS por transação
                                                                ┌──────▼──────┐
                                                                │ PostgreSQL  │
                                                                └─────────────┘
```

## Backend (`backend/app`)

| Camada | Arquivos | Responsabilidade |
|---|---|---|
| Configuração | `config.py` | `Settings` (pydantic-settings) a partir do ambiente; recusa placeholders em produção |
| Banco | `db.py`, `models/`, `migrations/` | engine/sessão, hook de RLS, modelos, migrações |
| Domínio | `domain.py` | vocabulários controlados (categorias, ocasiões, cores, medidas, consentimentos) |
| Serviços | `services/` | regras de negócio puras ou com sessão; não conhecem HTTP |
| Provedores | `providers/` | interfaces (`Protocol`) + implementações; trocados em teste na fronteira de rede |
| API | `api/v1/*.py`, `schemas/`, `deps.py`, `errors.py` | validação, autenticação, envelope de erro, limites |
| Operação | `main.py`, `logging_setup.py`, `ratelimit.py`, `scripts/` | middlewares, logs JSON sem dados sensíveis, health, tarefas |

Escolhas: síncrono (SQLAlchemy sync + workers do uvicorn) por simplicidade e porque o gargalo é o LLM, com timeout; serviços recebem `Providers` explicitamente (injeção simples, testável).

## App (`app/lib`)

| Pasta | Conteúdo |
|---|---|
| `core/` | `config.dart` (URL via `--dart-define`), `api_client.dart` (dio, envelope de erro, refresh único, offline), `models.dart` (views tipadas sobre JSON), `providers.dart` (sessão, catálogo, perfil, guarda-roupa) |
| `design/` | `tokens.dart`, `theme.dart`, `components/` (básicos, peça, card de look) |
| `features/` | uma pasta por área: `auth`, `onboarding`, `today`, `wardrobe`, `stylist`, `discover`, `profile` |
| `router.dart` | rotas, `StatefulShellRoute` com 5 abas, redirecionamento por sessão/onboarding |

Flutter 3.50 separou o Material em `material_ui`; o projeto já usa o pacote novo.

## Fronteiras de confiança

- O app é **não confiável**: toda regra (consentimento, propriedade, limites) é aplicada no backend.
- O modelo de linguagem é **não confiável**: saída validada por esquema e por aterramento.
- Provedores externos (clima) têm timeout, cache e degradação explícita (`weather_status`).

## Escala (quando necessário)

1. Várias instâncias da API → rate limit e cache de clima em Redis.
2. Armazenamento local → objeto S3-compatível com URLs pré-assinadas.
3. LLM concorrente → servidor com batching (vLLM/llama.cpp `--parallel`) ou fila; o benchmark mostrou 4 requisições simultâneas a 0,87 s cada para respostas curtas.
4. Tarefas periódicas (limpeza) → agendador do host (cron/systemd timer) ou worker.
