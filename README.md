# Personal Stylist AI

Estilista pessoal com guarda-roupa digital, pensado para o Brasil: monta looks **só com peças que a pessoa tem**, explica o porquê, considera ocasião e clima, sugere tamanho **apenas com tabela real da marca** e trata moda inclusiva/plus-size como padrão, não exceção.

> Estado: MVP (Release 1) funcional em ambiente de desenvolvimento. Veja [docs/IMPLEMENTATION_STATUS.md](docs/IMPLEMENTATION_STATUS.md) para o que está pronto, o que é parcial e o que depende de decisão.

## Estrutura

```
app/        App Flutter (Android, iOS, Web) — Riverpod, go_router, Material decoupled (material_ui)
backend/    API FastAPI + PostgreSQL (RLS) + Alembic; motor de looks determinístico; provedores plugáveis
docs/       Especificação, arquitetura, design system, IA, privacidade, testes, deploy, pesquisa
```

## Rodando localmente

Pré-requisitos: Python 3.13, PostgreSQL 16, Flutter 3.50+.

```bash
python3 -m venv .venv && .venv/bin/pip install -r backend/requirements-dev.txt
```

```bash
cp .env.example backend/.env   # edite os valores CHANGE_ME
```

Crie um papel **sem superusuário** (superusuários ignoram Row-Level Security) e os bancos:

```bash
sudo -u postgres psql -c "CREATE ROLE stylist LOGIN PASSWORD 'stylist_dev' NOSUPERUSER NOBYPASSRLS" -c "CREATE DATABASE stylist_dev OWNER stylist" -c "CREATE DATABASE stylist_test OWNER stylist"
```

```bash
cd backend && ../.venv/bin/alembic upgrade head && ../.venv/bin/python -m scripts.seed_demo
```

```bash
cd backend && DEMO_MODE=true ../.venv/bin/uvicorn app.main:app --port 8000
```

```bash
cd app && flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000
```

Conta de demonstração criada pelo seed: `demo@exemplo.com` / `DemoStylist2026` (11 peças, 9 delas com fotos reais recortadas, créditos em `backend/demo_assets/CREDITS.md`, e uma tabela de tamanhos **fictícia**, visível só com `DEMO_MODE=true`).

### Modelo de linguagem (opcional)

O app funciona sem LLM (textos por regras). Para ativar o Qwen (VPS ou local) aponte `LLM_PROVIDER=openai_compatible`, `LLM_BASE_URL` e `LLM_API_KEY` no `.env`. Diagnóstico do endpoint: `python -m scripts.probe_llm`. O endereço e a chave ficam **só no backend**.

## Testes

```bash
cd backend && ../.venv/bin/ruff check app tests scripts migrations && ../.venv/bin/python -m pytest tests -q
```

```bash
cd app && flutter analyze && flutter test
```

Detalhes e evidências em [docs/TESTING.md](docs/TESTING.md).

## Documentação

| Documento | Conteúdo |
|---|---|
| [PROJECT_AUDIT](docs/PROJECT_AUDIT.md) | Auditoria do ambiente e do repositório |
| [PRODUCT_SPEC](docs/PRODUCT_SPEC.md) | Escopo do MVP, regras de produto |
| [UX_FLOWS](docs/UX_FLOWS.md) | Fluxos e estados de tela |
| [DESIGN_SYSTEM](docs/DESIGN_SYSTEM.md) | Tokens, tipografia, contraste WCAG |
| [ARCHITECTURE](docs/ARCHITECTURE.md) · [Decisões](docs/architecture/ARCHITECTURE_DECISIONS.md) | Componentes e ADRs |
| [DATABASE](docs/DATABASE.md) · [API](docs/API.md) | Esquema, RLS, endpoints |
| [AI_PIPELINE](docs/AI_PIPELINE.md) | Motor de looks, LLM, fotos, cor, tamanhos |
| [PRIVACY_AND_SECURITY](docs/PRIVACY_AND_SECURITY.md) | LGPD, consentimentos, ameaças, incidentes |
| [TESTING](docs/TESTING.md) · [DEPLOYMENT](docs/DEPLOYMENT.md) | Qualidade e operação |
| [research/](docs/research/) | Pesquisa, benchmark do Qwen, licenças |

## Licenças de terceiros

Fontes Instrument Serif e DM Sans (SIL OFL 1.1, incluídas em `app/assets/fonts`), ícones Lucide (ISC). Lista completa em [docs/research/ASSET_LICENSES.md](docs/research/ASSET_LICENSES.md). A licença deste repositório ainda não foi definida pelo titular.
