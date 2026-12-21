# Design system — "Contemporary Fashion Editorial"

Implementação: `app/lib/design/tokens.dart`, `theme.dart`, `components/`.

## Cores

Contraste medido com a fórmula WCAG 2.x (luminância relativa), 2026-12-20.

| Token | Hex | Uso | Contraste |
|---|---|---|---|
| forest | `#244B3B` | ações principais, texto sobre claro | 8,76:1 sobre ivory |
| deepForest | `#18372C` | títulos de destaque, ícones | — |
| sage | `#A8B7A0` | apenas decorativo | — |
| sageTint | `#E3EADF` | superfícies de destaque suave | — |
| ivory | `#F6F2E9` | fundo do app | — |
| paper | `#FFFEFA` | cartões, campos | — |
| charcoal | `#252923` | texto principal | 13,2:1 sobre ivory |
| muted | **`#646960`** | texto secundário | 5,04:1 (o `#777B72` do brief dá 3,87:1 — reprovado para texto) |
| clay | `#B9795B` | só decorativo | 3,16:1 — não usar em texto |
| clayDeep | `#9A5A3E` | texto de destaque/eyebrow | 4,81:1 |
| border | `#E5E0D6` | divisórias decorativas | — |
| outline | `#8A8F84` | bordas de controles | 3,28:1 (≥ 3:1 para não-texto) |
| success / warning / error | `#1E6B47` / `#8A5A00` / `#B3261E` | estados | 6,40 / 5,87 / 6,48:1 |

Regra: cor nunca é o único sinal (status também têm ícone e texto).

## Tipografia

- **Instrument Serif** (display): títulos de tela e números de destaque, 30–40 px, altura de linha 1,05, itálico como ênfase ("*já tem*").
- **DM Sans** variável (interface): corpo 15–16, rótulos 12–14, eyebrow 12 em caixa alta com espaçamento. Como é variável, o tema define `fontWeight` **e** o eixo `wght`.
- Fontes embarcadas (sem CDN). Licenças OFL exibidas em "Licenças de código aberto".

## Espaço, forma, movimento

- Espaçamento: 4, 8, 12, 16, 24, 32, 48; margem lateral 20.
- Raios: 6 (imagens de peça — editorial, quase quadrado), 12 (botões, campos, cartões), 20 (superfícies de destaque), pílula só em chips.
- Movimento: 150/220 ms; respeita "reduzir movimento" do sistema (`Motion.of`).

## Acessibilidade

- Alvos de toque ≥ 48 dp (Android) — acima de iOS 44 pt e WCAG 2.5.8 (24 px). Verificado em teste com `androidTapTargetGuideline` e `labeledTapTargetGuideline`.
- Chips expostos como caixas de seleção com rótulo (verificado na árvore de acessibilidade do build web).
- Imagens com `semanticLabel`; clima, progresso do onboarding e "digitando…" com rótulos próprios.
- Texto escalável; telas largas limitadas a 640 px de coluna.

## Componentes

| Componente | Função |
|---|---|
| `Eyebrow`, `SectionHeader` | hierarquia editorial |
| `Surface` | cartão com borda fina, opcionalmente tocável |
| `Notice` (info/aviso/erro/sucesso) | mensagens honestas: limitações, clima ausente, faltas |
| `ConfidenceBadge` | nível de confiança (baixa/média/alta) com barras + texto |
| `ChoiceWrap` | chips de escolha única ou múltipla |
| `GarmentThumb`, `GarmentCard` | peça com recorte consistente e fallback de cor + ícone |
| `OutfitCollage`, `OutfitCard` | look com peça principal em destaque, motivos, condições, trocas e ações |
| `EmptyState`, `ErrorView`, `LoadingView`, `AsyncView` | estados vazios, erro com nova tentativa, carregamento |

## Tom de voz

Português do Brasil, direto e gentil. Nada de julgamento de corpo ("valorizar", "disfarçar"). Limitações ditas com clareza ("não vou chutar um tamanho"). Medidas fora da tabela são "limite da tabela da marca, não de você".
