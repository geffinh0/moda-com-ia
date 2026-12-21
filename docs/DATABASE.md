# Banco de dados

PostgreSQL 16, SQLAlchemy 2.1 (síncrono, psycopg 3), migrações Alembic em `backend/migrations/versions/`:

- `0001_initial_schema` — tabelas, chaves, índices.
- `0002_row_level_security` — `ENABLE` + `FORCE ROW LEVEL SECURITY` e política `owner_isolation` nas tabelas de dados pessoais.

Upgrade e downgrade completos são exercitados a cada execução da suíte de testes (`conftest.py` faz `downgrade base` → `upgrade head`).

## Isolamento por usuário (RLS)

Toda transação de uma requisição autenticada executa `set_config('app.user_id', '<uuid>', true)` (escopo da transação) num evento `after_begin` do SQLAlchemy. A política:

```sql
CREATE POLICY owner_isolation ON <tabela>
  USING (user_id = NULLIF(current_setting('app.user_id', true), '')::uuid)
  WITH CHECK (user_id = NULLIF(current_setting('app.user_id', true), '')::uuid);
```

Sem `app.user_id`, nenhuma linha é visível. É uma **segunda camada**: os serviços também filtram por `user_id`. O teste `test_rls_blocks_rows_even_without_app_filters` prova que uma consulta sem filtro não enxerga dados de outra conta.

**Requisito operacional:** a aplicação deve conectar com papel `NOSUPERUSER NOBYPASSRLS` (superusuários ignoram RLS mesmo com `FORCE`). A API recusa iniciar em produção caso contrário, e `/health` informa `row_level_security_effective`.

## Tabelas

| Tabela | RLS | Conteúdo |
|---|---|---|
| `users` | não¹ | conta: e-mail (único), hash argon2id, nome, cidade (código IBGE), fuso, preferências de notificação |
| `refresh_tokens` | não¹ | hash SHA-256 do token, família (para revogação em cadeia), expiração, revogação |
| `consents` | sim | histórico por finalidade e versão (concedido/revogado, data) — o estado atual é o registro mais recente |
| `audit_events` | não² | eventos de segurança/privacidade (login, exclusão, consentimento), sem conteúdo pessoal; após exclusão de conta guarda só referência com hash |
| `style_profiles` | sim | objetivos, ocasiões, estilos preferidos/evitados, caimento, cores, conforto, contexto, orçamento, data de conclusão do onboarding |
| `body_measurements` | sim | uma linha por medida (`user_id`+`measurement_key` único), sempre normalizada em cm/kg, data e nota |
| `brand_size_references` | sim | "na marca X uso Y" informado pela pessoa |
| `media_objects` | sim | arquivo armazenado: chave, tipo, bytes, dimensões, finalidade (`garment_original`, `garment_thumb`, `temp_upload`…), expiração e proveniência (EXIF removido, recorte, análise) |
| `wardrobe_items` | sim | peça: nome, categoria/subcategoria, cores (chaves + hex), estampa, material, formalidade 1–5, aquecimento 1–5, caimento, estilos, estações, marca, tamanho, notas, favorita, lavanderia, uso, arquivamento, metadados de IA e se foram confirmados |
| `wear_events` | sim | data de uso por peça (idempotente por dia) |
| `outfits` / `outfit_items` | sim | look gerado ou manual, ocasião, contexto de clima, explicação, pontuação e sinais, status (`suggested`, `saved`, `worn`, `rejected`), papéis das peças |
| `outfit_feedback` | sim | tipo de feedback e peça relacionada |
| `color_profiles` | sim | resultado, paleta, medições derivadas (sem imagem), confiança, limitações, consentimento usado, correção manual |
| `size_charts` | não³ | tabelas por marca/categoria/linha com proveniência obrigatória: URL, tipo de fonte, data de conferência, base de medida, nota de licença/permissão, status (`active`, `stale`, `demo`, `retired`) |
| `size_recommendations` | sim | histórico de sugestões com instantâneo das medidas usadas |
| `stylist_conversations` / `stylist_messages` | sim | conversa, mensagens, contexto usado, looks citados, quem gerou o texto |
| `ai_interactions` | sim | tarefa, provedor, latência, status — sem prompt completo |

¹ Necessárias antes de existir um usuário autenticado (login/refresh); acesso só pelos serviços de autenticação.
² Log de sistema; não é exposto pela API.
³ Dado de referência compartilhado, sem dado pessoal.

Todas as tabelas com `user_id` têm índice nele e `ON DELETE CASCADE` a partir de `users` (exceto `audit_events`, que usa `SET NULL`), de modo que a exclusão de conta remove todos os dados pessoais; os arquivos são apagados antes pelo serviço de privacidade (verificado no banco em 2026-12-21).

## Manutenção

- `python -m scripts.cleanup_expired` — apaga uploads temporários expirados (arquivo + registro). Agendar a cada hora.
- `python -m scripts.import_size_chart <arquivo.json>` — importa tabela de tamanhos; recusa arquivo sem proveniência; marca `stale` se conferida há mais de 1 ano.
- Backups: ver [DEPLOYMENT.md](DEPLOYMENT.md).
