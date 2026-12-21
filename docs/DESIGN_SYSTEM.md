# Design system — Digital Couture

Direção escolhida em 2026-12-21: **A (Ateliê de Prova) como estrutura, com C (Revista Viva) nas telas de conteúdo**. Exploração e alternativas em `docs/design/DIGITAL_COUTURE_ART_DIRECTION.md` e `docs/lab/`. Implementação: `app/lib/design/tokens.dart`, `theme.dart`, `components/`.

## Cores

App escuro. Paleta bruta em `Couture`; telas usam os nomes semânticos de `AppColors`. Contraste medido com a fórmula WCAG 2.x em 2026-12-21.

| Token | Hex | Uso | Contraste |
|---|---|---|---|
| ground | `#171916` Obsidian | fundo do app | — |
| surface | `#20231F` Dark Surface | campos, folhas, painéis | — |
| raised | `#183B30` Deep Forest | superfície selecionada ou de aviso | — |
| ink | `#F1EBDD` Bone | texto | 13,4:1 sobre surface, 14,9:1 sobre ground |
| inkStrong | `#FBF9F4` Chalk | números de destaque | — |
| inkMuted | `#B0A89B` | texto secundário | 6,75:1 sobre surface, 5,23:1 sobre raised |
| accent | `#BFA06F` (latão para texto) | ações em texto, ícones, itálicos de marcação | 6,41:1 sobre surface, 4,96:1 sobre raised |
| Couture.brass | `#A88758` | só linhas e marcas (sublinhado de aba, costura da navegação, réguas) | 3,67:1 sobre Deep Forest: reprova para texto |
| onAccent | `#171916` | texto sobre botão cheio (Bone) | 14,9:1 |
| terraText | `#D08E72` | texto de destaque raro (bloco da IA) | 5,90:1 sobre surface |
| outline | `#857E72` | bordas de controles | 3,95:1 (≥ 3:1 para não-texto) |
| line | `#34372F` | divisórias decorativas | — |
| success / warning / error | `#8FC4A3` / `#D9B26A` / `#E59484` | estados | ≥ 5,2:1 sobre raised e sobre os fundos tingidos |

Taupe `#8B8175` e Terracotta `#A65F48` ficam decorativos. Cor nunca é o único sinal.

## Tipografia

- **Bodoni Moda** (variável, eixos `wght` e `opsz`): só display. Título de tela, numeral do dia, número de combinações, perguntas ao Stylist, nomes de seção da arara, itálico como nota ("Dia a dia", "11 peças").
- **Manrope** (variável): todo o resto, algarismos tabulares onde há contagem.
- **Eixo óptico limitado a 18 por padrão.** Acima de ~20 a Bodoni Moda transforma as barras de hífen, travessões, menos, + e = em fios que somem na tela ("Guarda-roupa" vira "Guarda roupa"). `display(highContrast: true)` libera o eixo só para texto fixo sem esses sinais (numeral do dia, mês, número de combinações). Teste em `app/test/app_test.dart`.
- Sem rótulos em caixa-alta espaçada, sem separadores "·" ou setas "→".

## Materiais

| Material | Arquivo | Licença |
|---|---|---|
| Nogueira da mesa de corte e da prateleira | `app/assets/textures/walnut.webp` | CC0 (Poly Haven) |
| Cabide de madeira da arara | `app/assets/textures/cabide.webp` | Unsplash License |
| Fotos da conta demo | `backend/demo_assets/*.webp` | Unsplash License, créditos no `CREDITS.md` da pasta |

## Espaço, forma, movimento

- Espaçamento 4, 8, 12, 16, 24, 32, 48; margem lateral 20.
- Raios quase retos (2 e 4, alfaiataria); 10 na mesa de corte; pílula só nos chips de formulário.
- Movimento: 160 ms (resposta), 320 ms (peça assentando), 560 ms (troca de look na mesa). Tudo vira zero com "reduzir movimento" (`Motion.of`).

## Componentes

| Componente | Arquivo | Função |
|---|---|---|
| `CuttingTable` | `components/cutting_table.dart` | o look disposto por papel sobre nogueira com verniz Deep Forest e linhas de molde |
| `TablePiece` | idem | uma peça: recorte com sombra de contato só se o backend removeu o fundo (`images.processed`); foto com fundo vira ficha; sem foto vira etiqueta com cor e nome |
| `TableSurface` | idem | a superfície de nogueira, reutilizada em boas-vindas, detalhe da peça e prateleira |
| `WardrobeRail` | `components/rail.dart` | seção do guarda-roupa: barra com cabides reais ou prateleira de nogueira; rola de lado |
| `WordTabs` | `components/couture.dart` | escolha entre palavras com sublinhado de latão (ocasiões, categorias, filtros, lavanderia) |
| `DateNumeral` | idem | dia do mês em Bodoni de alto contraste, atrás das peças |
| `OutfitCard` / `LiveOutfitCard` | `components/outfit_card.dart`, `features/today/outfit_actions.dart` | mesa + porquê + ações; usado em Hoje e no Stylist |
| `Eyebrow` | `components/basics.dart` | nota em itálico Bodoni (substitui o rótulo em caixa-alta) |
| `Notice`, `ConfidenceBadge`, `ChoiceWrap`, estados | `components/basics.dart` | infraestrutura: mensagens honestas, confiança, formulários |

## Acessibilidade

- Alvos ≥ 48 dp (teste com `androidTapTargetGuideline` e `labeledTapTargetGuideline`).
- Cada peça na mesa é um botão com papel e nome falados ("Parte de cima: Tricô off-white"); `WordTabs` expõe seleção; a navegação inferior expõe o item atual.
- O numeral do dia é decorativo e fica fora da árvore de acessibilidade; a data também está em texto.
- Peças na lavanderia ficam esmaecidas na arara e o status é dito em texto e na semântica.

## Tom de voz

Português do Brasil, direto e gentil. Nada de julgamento de corpo. Limitações ditas com clareza. Clima com a fonte creditada.
