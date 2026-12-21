# Testes

## Backend — 66 testes (pytest), lint ruff

```bash
cd backend && ../.venv/bin/ruff check app tests scripts migrations && ../.venv/bin/python -m pytest tests -q
```

Última execução (2026-12-21): `All checks passed!` · `66 passed in 9.50s`.

Banco **real** (PostgreSQL `stylist_test`), migrado do zero por Alembic a cada sessão de teste (downgrade + upgrade), `TRUNCATE` entre testes. Provedores externos são trocados **apenas na fronteira de rede** (clima com `httpx.MockTransport`, LLM com um falso que devolve textos controlados) — a lógica real roda.

| Arquivo | Cobre |
|---|---|
| `test_outfit_engine.py` (18) | peças indisponíveis excluídas, ocasião de trabalho prefere formais, frio exige camada e exclui shorts, calor remove camadas pesadas, chuva penaliza calçado aberto, calçado faltando é sinalizado (não inventado), poucas peças, categorias evitadas e conforto, harmonia de cor, duas estampas penalizadas, recência, feedback e looks rejeitados, "outro look" exclui anteriores, peça obrigatória, troca mantém o resto, pesos configuráveis, saída determinística |
| `test_sizing.py` | validação de tabela, conversão de unidades, folga por caimento, entre tamanhos, fora da tabela (acima/abaixo), faltam medidas, tabela antiga, aviso de demonstração |
| `test_color_and_vision.py` | Lab/ΔE, subtom e contraste com amostras, papel branco, confiança limitada, paletas; visão heurística (cores, estampa, fundo complexo) |
| `test_api.py` | cadastro/login/refresh com rotação e reuso, rate limit, isolamento entre contas **e RLS sem filtro**, perfil e medidas (polegadas→cm), consentimentos (403 sem consentimento), upload com EXIF/limites/URL adulterada, filtros do guarda-roupa, looks (recomendar, salvar, usar, trocar, feedback), clima MET Norway (User-Agent, arredondamento, cache, falha), explicação por IA com aterramento e fallback, intenções do stylist em pt-BR (incl. "sem comprar"), resposta de LLM incompleta → regras, tamanhos (sem tabela, escolha de linha, demo), cor, exportação, exclusão de conta com remoção de arquivos, health com RLS efetiva |

## App — 8 testes (flutter_test), analisador

```bash
cd app && flutter analyze && flutter test
```

Última execução: `No issues found!` · `All tests passed!` (8). Cobre parsing de modelos, leitura de consentimentos, mapeamento de filtros para a API, `OutfitCard` (motivos, aviso de clima, botão de IA), `ChoiceWrap`, `ConfidenceBadge` e diretrizes de acessibilidade (alvo de toque 48 dp e rótulos).

## Fluxos de ponta a ponta (build web + API real + Qwen local)

Playwright dirigindo o build web (`flutter build web`) contra a API em execução com `DEMO_MODE=true` e o Qwen local, em viewport 390×844. Executados em 2026-12-21:

- cadastro → onboarding completo → "Adicionar primeira peça" → salvar → peça listada ("1 peça");
- login demo → montar looks (3 sugestões) → ocasião "Trabalho" → explicação por IA (200, ~19 s em CPU compartilhada);
- stylist: "O que vestir para um jantar hoje?" → resposta do modelo com looks (200, ~16 s);
- **clima real** (após liberar `api.met.no` no ambiente): São Paulo 23 °C, chuva fraca, via MET Norway; os looks vieram marcados como ajustados ao clima e a sandália aberta foi excluída com o aviso "Ficaram de fora: 1 por calçado aberto em dia de chuva";
- todas as abas e telas empilhadas renderizadas; árvore de acessibilidade inspecionada (chips como caixas de seleção rotuladas).

Defeitos encontrados por esses testes e corrigidos: erro "Erro inesperado." após salvar a primeira peça (a peça era salva, mas a tela tentava voltar sem histórico); dica de senha cortada; filtros ocupando 3 linhas; rótulo da aba quebrando; texto "pouco usadas" incorreto para peças muito usadas mas paradas.

Capturas: `docs/screenshots/`.

## Não testado / limitações

- VPS real do Qwen (endpoint não fornecido).
- Builds Android/iOS em dispositivo; câmera real; leitores de tela nativos (TalkBack/VoiceOver).
- Carga e concorrência da API; testes de penetração.
- CI (`.github/workflows/ci.yml`) executado no GitHub Actions em 2026-12-21: jobs `backend` e `app` com sucesso.
