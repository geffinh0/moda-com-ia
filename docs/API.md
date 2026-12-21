# API

Base: `/api/v1`. JSON em UTF-8, textos de usuário em pt-BR. Contrato vivo: `GET /openapi.json` e `/docs` (desativado em produção). A tabela abaixo foi gerada a partir do OpenAPI em execução em 2026-12-21 (52 operações).

## Convenções

- **Autenticação**: `Authorization: Bearer <access_token>` (JWT, 15 min). Renovação em `POST /auth/refresh` com o refresh token opaco (rotacionado a cada uso; reuso revoga a família). O app tenta renovar uma vez ao receber 401.
- **Erros**: sempre `{"error": {"code", "message", "details"}}`, com `message` pronto para exibir. Códigos usados: `validation_error` (422), `unauthorized` / `invalid_credentials` / `invalid_refresh` (401), `consent_required` (403 ao usar recurso sem consentimento, `details.purpose`; 422 no cadastro sem aceite), `not_found` / `upload_not_found` (404), `email_taken` (409), `too_large` (413), `invalid_image`, `confirmation_required`, `invalid_swap`, `no_alternatives`, `role_not_in_outfit`, `item_not_in_outfit` (422), `rate_limited` (429, `details.retry_after`), `ai_failed` (502), `ai_unavailable` (503).
- **Isolamento**: recursos de outra pessoa respondem 404 (não 403), para não revelar existência.
- **Mídia**: imagens nunca têm URL pública fixa; as respostas trazem `/media/{key}?exp=…&sig=…` válido por 5 min.
- **Cabeçalhos**: `X-Request-ID` (aceito/gerado e devolvido), `Cache-Control: no-store`.
- **Vocabulários**: `GET /catalog` devolve categorias, ocasiões, cores (com hex), caimentos, estampas, estações, medidas (com instrução de como medir), status de lavanderia, tipos de feedback e cidades. O app não fixa esses valores no código.

## Fluxos principais

| Fluxo | Chamadas |
|---|---|
| Cadastro | `POST /auth/register` (aceite de termos e privacidade) → `GET /me` → `PUT /me/style-profile` com `mark_onboarding_complete` |
| Peça com foto | `PUT /me/consents` (`garment_image_processing`) → `POST /wardrobe/analyze-image` (multipart `file`) → `POST /wardrobe` com `upload_id` e `ai_suggestions_accepted` |
| Look do dia | `POST /outfits/recommend` `{occasion, limit, exclude_outfit_ids}` → `POST /outfits/{id}/status` (`save`/`wear`/`reject`/`unsave`) · `GET …/swap-options?role=` → `POST …/swap-item` · `POST …/feedback` · `POST …/explain-ai` |
| Stylist | `POST /stylist/chat` `{message, conversation_id?}` → resposta + looks + `context_used` |
| Cor | `POST /color-analysis` `{skin[], hair?, eyes?, white_reference?, checklist}` (somente hex) → `POST /color-analysis/{id}/correct` · `DELETE /color-analysis` |
| Tamanho | `GET /size-charts/brands` → `GET /size-charts?brand=` → `POST /sizing/recommend` `{size_chart_id, fit_preference?}` |
| Titular | `GET /privacy/export` · `POST /privacy/delete-account` `{"confirm": "EXCLUIR"}` |

### `POST /outfits/recommend` — resposta

```json
{
  "outfits": [{"id": "…", "occasion": "trabalho", "status": "suggested", "score": 0.81,
               "items": [{"role": "top", "role_label": "Parte de cima", "item": {"id": "…", "name": "…", "images": {"thumb_url": "/media/…"}}}],
               "explanation": {"source": "regras", "resumo": "…", "por_que_funciona": ["…"], "condicoes": ["…"],
                               "trocas": [{"role": "shoes", "suggestion": "…"}], "faltando": [], "ajustado_ao_clima": true},
               "signals": {"occasion": 0.9, "weather": 0.8}, "weather": {"temperature_c": 24.0}}],
  "weather": {"provider": "met_norway", "attribution": "Dados: MET Norway (CC BY 4.0)", "location_label": "São Paulo - SP"},
  "weather_status": "ok",
  "excluded_counts": {"para lavar ou lavando": 2},
  "weights": {"occasion": 0.24},
  "message": null
}
```

`weather_status` ∈ `ok | unavailable | not_configured | no_location`; quando não é `ok`, os looks trazem a condição "não ajustado à temperatura".

### `POST /sizing/recommend` — status

`recomendado | entre_tamanhos | fora_da_tabela | faltam_medidas | sem_tabela | escolha_a_linha`. Todo resultado com tabela inclui `chart` (marca, fonte, tipo de fonte, data de conferência, base de medida, status).

## Endpoints

### auth

| Método | Caminho | Autenticado |
|---|---|---|
| `POST` | `/api/v1/auth/register` | não |
| `POST` | `/api/v1/auth/login` | não |
| `POST` | `/api/v1/auth/refresh` | não |
| `POST` | `/api/v1/auth/logout` | não |

### perfil

| Método | Caminho | Autenticado |
|---|---|---|
| `GET` | `/api/v1/me` | sim |
| `PATCH` | `/api/v1/me/profile` | sim |
| `GET` | `/api/v1/me/style-profile` | sim |
| `PUT` | `/api/v1/me/style-profile` | sim |
| `GET` | `/api/v1/me/measurements` | sim |
| `PUT` | `/api/v1/me/measurements` | sim |
| `GET` | `/api/v1/me/size-references` | sim |
| `POST` | `/api/v1/me/size-references` | sim |
| `DELETE` | `/api/v1/me/size-references/{ref_id}` | sim |

### privacidade

| Método | Caminho | Autenticado |
|---|---|---|
| `GET` | `/api/v1/me/consents` | sim |
| `PUT` | `/api/v1/me/consents` | sim |
| `GET` | `/api/v1/privacy/export` | sim |
| `POST` | `/api/v1/privacy/delete-account` | sim |
| `DELETE` | `/api/v1/privacy/photos/{photo_id}` | sim |

### catálogo

| Método | Caminho | Autenticado |
|---|---|---|
| `GET` | `/api/v1/catalog` | não |

### guarda-roupa

| Método | Caminho | Autenticado |
|---|---|---|
| `GET` | `/api/v1/wardrobe` | sim |
| `POST` | `/api/v1/wardrobe` | sim |
| `POST` | `/api/v1/wardrobe/analyze-image` | sim |
| `GET` | `/api/v1/wardrobe/insights` | sim |
| `GET` | `/api/v1/wardrobe/{item_id}` | sim |
| `PATCH` | `/api/v1/wardrobe/{item_id}` | sim |
| `DELETE` | `/api/v1/wardrobe/{item_id}` | sim |
| `GET` | `/api/v1/wardrobe/{item_id}/history` | sim |
| `POST` | `/api/v1/wardrobe/{item_id}/mark-worn` | sim |
| `DELETE` | `/api/v1/wardrobe/{item_id}/photos` | sim |

### looks

| Método | Caminho | Autenticado |
|---|---|---|
| `POST` | `/api/v1/outfits/recommend` | sim |
| `GET` | `/api/v1/outfits` | sim |
| `POST` | `/api/v1/outfits` | sim |
| `GET` | `/api/v1/outfits/{outfit_id}` | sim |
| `POST` | `/api/v1/outfits/{outfit_id}/status` | sim |
| `POST` | `/api/v1/outfits/{outfit_id}/feedback` | sim |
| `GET` | `/api/v1/outfits/{outfit_id}/swap-options` | sim |
| `POST` | `/api/v1/outfits/{outfit_id}/swap-item` | sim |
| `POST` | `/api/v1/outfits/{outfit_id}/explain-ai` | sim |

### stylist

| Método | Caminho | Autenticado |
|---|---|---|
| `POST` | `/api/v1/stylist/chat` | sim |
| `GET` | `/api/v1/stylist/status` | sim |
| `GET` | `/api/v1/stylist/conversations` | sim |
| `GET` | `/api/v1/stylist/conversations/{conversation_id}` | sim |
| `DELETE` | `/api/v1/stylist/conversations/{conversation_id}` | sim |

### cores

| Método | Caminho | Autenticado |
|---|---|---|
| `POST` | `/api/v1/color-analysis` | sim |
| `DELETE` | `/api/v1/color-analysis` | sim |
| `GET` | `/api/v1/color-analysis/latest` | sim |
| `POST` | `/api/v1/color-analysis/{profile_id}/correct` | sim |

### tamanhos

| Método | Caminho | Autenticado |
|---|---|---|
| `GET` | `/api/v1/size-charts/brands` | sim |
| `GET` | `/api/v1/size-charts` | sim |
| `POST` | `/api/v1/sizing/recommend` | sim |

### clima

| Método | Caminho | Autenticado |
|---|---|---|
| `GET` | `/api/v1/weather` | sim |

### ops

| Método | Caminho | Autenticado |
|---|---|---|
| `GET` | `/health` | não |