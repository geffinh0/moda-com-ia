# Pipeline de IA

Princípio: **decisões são determinísticas e auditáveis; o modelo de linguagem só redige**. Nenhuma peça, tamanho ou cor é inventada por IA. Toda saída de IA é validada contra os dados reais e, se falhar, cai para o texto por regras — com indicação visível de quem gerou o texto ("texto por IA" / "texto por regras").

Por que assim: o modelo disponível na VPS (Qwen2.5-1.5B-Instruct) foi medido em [research/QWEN_BENCHMARK.md](research/QWEN_BENCHMARK.md): 8/10 respostas JSON válidas, mediana 12,6 s em CPU, e **0/5** em classificação de intenção. É bom para redigir textos curtos a partir de fatos dados; não é confiável para decidir.

## Motor de looks

Código: `backend/app/services/outfit_engine/engine.py`. Entradas: peças (views imutáveis), perfil de estilo, contexto (ocasião, data, clima, looks a excluir, peça obrigatória) e sinais de feedback.

1. **Restrições rígidas (`eligible`)** — removem peças arquivadas, para lavar/lavando, categorias evitadas e itens que violam requisitos de conforto declarados (ex.: "sem salto", "sem peças justas"). As exclusões são contadas por motivo e devolvidas em `excluded_counts`, para a interface dizer honestamente o que ficou de fora.
2. **Montagem** — estruturas válidas: parte de cima + parte de baixo + calçado, ou peça única + calçado; camada externa quando o clima pede; bolsa como complemento. Até 6 candidatos por papel (`POOL_LIMIT`).
3. **Regras de clima** — com chuva, calçados abertos são descartados se houver fechados; frio favorece `warmth` alto e camada; calor penaliza peças quentes e mangas longas pesadas.
4. **Pontuação** — soma ponderada (pesos configuráveis em `EngineWeights`, expostos na resposta):

| Sinal | Peso | O que mede |
|---|---|---|
| ocasião | 0,24 | formalidade da peça dentro da faixa da ocasião |
| clima | 0,20 | adequação térmica e chuva |
| cor | 0,18 | harmonia (neutros + 1 destaque, famílias de cor, paleta do usuário, cores evitadas) |
| estilo | 0,10 | tags de estilo preferidas/evitadas |
| recência | 0,08 | evita repetir o que foi usado nos últimos dias |
| caimento | 0,07 | caimento preferido |
| pouco usadas | 0,05 | dá chance a peças paradas |
| praticidade | 0,04 | combinações simples para o dia a dia |
| feedback | 0,04 | ajustes vindos de "gostei / não gostei / muito formal…" |

5. **Diversificação** — os looks devolvidos não repetem a mesma peça principal; "Outro look" exclui assinaturas já vistas.
6. **Explicação (`explain`)** — gerada por regras: resumo, "por que funciona", condições (inclusive "sem dados de clima: não ajustado à temperatura"), trocas possíveis e peças faltando. Fonte marcada `"source": "regras"`.

Trocar peça: `alternatives_for` reavalia só o papel escolhido mantendo o resto do look.

## Modelo de linguagem

Interface: `StylistLanguageProvider` (`backend/app/providers/language.py`), com implementação para qualquer endpoint **OpenAI-compatível** (`/v1/chat/completions`: llama.cpp, vLLM, Ollama) e `NullLanguageProvider`. O endereço e a chave ficam no backend; o app nunca fala com o modelo.

Usos:

- **Explicação do look** (`POST /outfits/{id}/explain-ai`) — exige consentimento `ai_text_processing`. Envia apenas nomes, cores e papéis das peças, ocasião e clima (nenhuma foto, nenhuma medida). Saída em JSON Schema (`response_format`), validada por Pydantic. **Validação de aterramento:** se o texto citar peça que não está no look, é rejeitado (`ai_failed`) e a explicação por regras continua.
- **Chat do stylist** (`POST /stylist/chat`) — a intenção é detectada por **regras em pt-BR** (não pelo LLM, por causa do benchmark). O motor gera os looks; o LLM só redige a resposta. Duas validações: (1) não citar peças de fora do look; (2) **citar todas as peças do look principal** (exceto bolsa). Falhou → resposta por regras. Achado real: sem a validação (2), o Qwen omitia a parte de cima.

Registro: cada chamada gera `AIInteraction` com tarefa, provedor, latência e status — **sem o prompt completo e sem dados sensíveis** em logs comuns.

Limites: 20 chamadas de IA/min por usuário (configurável). Timeout 30 s, 1 nova tentativa.

## Fotos

Código: `backend/app/services/images.py`, `backend/app/providers/vision.py`.

1. Upload exige consentimento `garment_image_processing`.
2. Validação: decodificação real da imagem (não só a extensão), JPEG/PNG/WEBP, até 10 MB, mínimo 64 px.
3. **Remoção de EXIF** (inclui GPS) por recodificação; original limitado a 2048 px + miniatura de 512 px.
4. Recorte de fundo opcional (`BACKGROUND_PROVIDER=rembg`, modelo `birefnet-general-lite`, MIT; modelos `bria-*` bloqueados por licença não comercial).
5. **Análise heurística de cor**: estima o fundo pela borda, k-means em CIELAB sobre o primeiro plano, mapeia para o vocabulário de cores do app e estima estampa (liso/estampado) com confiança. **Nunca** infere categoria, pessoa, corpo, gênero ou etnia.
6. O resultado vira **sugestão marcada** no formulário ("sugestão"); a pessoa confirma ao salvar. `ai_suggestions_accepted` registra quais campos vieram da análise.
7. Upload não salvo expira em 24 h (`scripts/cleanup_expired.py`). URLs de mídia são assinadas (HMAC, 5 min).

## Coloração

Código: `backend/app/services/color_analysis.py`, tela `app/lib/features/discover/color_screen.dart`.

- A selfie é decodificada **no aparelho**; a pessoa toca pele (1–4 pontos), cabelo, olhos e um papel branco. O app calcula a média de um quadrado 7×7 de pixels e envia **somente os códigos hexadecimais**. A foto não sai do aparelho e é descartada da memória após o envio.
- Servidor: balanço de branco pelo papel (quando houver), conversão para CIELAB, ITA° e ângulo de matiz h* para subtom, contraste pele×cabelo/olhos. Resultado: direção (quente/frio/neutro × claro/profundo), paleta de neutros, destaques e "talvez evitar perto do rosto".
- **Confiança máxima "média"** (nunca "alta"), limitações sempre exibidas, checklist de captura reduz a confiança quando não cumprido. A pessoa pode corrigir a direção ou apagar tudo.
- A análise não se relaciona com saúde ou etnia e não é usada para nenhum outro fim.

## Tamanhos

Código: `backend/app/services/sizing.py`, `backend/scripts/import_size_chart.py`.

- Só recomenda com **tabela real e com proveniência**: marca, categoria, linha, URL/fonte, tipo de fonte, data de conferência, base de medida (corpo ou peça) e nota de licença/permissão. **Nunca inventa tabela.** Sem tabela → status `sem_tabela` e o app diz isso.
- Base "corpo": compara as medidas com as faixas. Base "peça": soma folga conforme o caimento desejado (`EASE_BY_FIT`).
- Status: `recomendado`, `entre_tamanhos` (com alternativa), `fora_da_tabela` (o texto deixa claro que é limite da tabela da marca, não da pessoa), `faltam_medidas`.
- Tabela conferida há mais de 365 dias → confiança reduzida e aviso. Tabela `demo` → aviso explícito.
- Normas ABNT (NBR 16933 feminino, NBR 16060 masculino) são voluntárias e pagas; não há padrão nacional para plus-size (G1–G4 varia por marca). Por isso o produto depende de tabelas por marca, importadas com permissão.
