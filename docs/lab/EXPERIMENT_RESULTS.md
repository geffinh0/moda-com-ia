# Resultados dos experimentos

Avaliação com as 9 perguntas da skill `flutter-autoral` e a rubrica ponderada (originalidade 25, identidade 20, interação 20, hierarquia 15, consistência 10, performance/a11y 10). Notas de 0 a 5 por critério, convertidas para 100. São julgamentos de design feitos por mim sobre as capturas em `screenshots/`, não medições com usuários.

| # | Orig. | Ident. | Inter. | Hier. | Cons. | Perf/a11y | Total | Veredito |
|---|---|---|---|---|---|---|---|---|
| 01 Creative Canvas | 5 | 5 | 2 | 4 | 4 | 4 | **81** | Viável — base para "Hoje" |
| 02 Gesture Lab | 4 | 4 | 5 | 3 | 4 | 4 | **80** | Viável — montar look à mão |
| 03 Shader Lab | 3 | 4 | 3 | 3 | 4 | 2 | **63** | Parcial — só `fabric_light` e `cut_transition` |
| 04 Motion Lab | 4 | 4 | 4 | 5 | 4 | 4 | **83** | Viável — foco em peça |
| 05 Editorial Lab | 5 | 5 | 2 | 4 | 4 | 4 | **81** | Viável em doses (Descobrir, Stylist) |
| 06 Interactive Wardrobe | 4 | 5 | 4 | 3 | 4 | 3 | **77** | Viável com ajuste de densidade |

## O que fica

- **Peças em foto recortada com sombra de contato** sobre superfícies reais. Foi a mudança que mais elevou identidade: os vetores pareciam ilustração infantil; as fotos parecem um ateliê.
- **Numeral/título em serifa atrás das peças** (E01, E05). Hierarquia forte sem caixas.
- **Foco que dá o palco a uma peça** (E04): responde "por que essa peça?" sem abrir outra tela.
- **Gestos com caminho por toque e semântica** (E02, E06). Nenhum gesto é o único caminho.
- **Corte como transição de look** (E03): diz "trocar roupa" melhor que um fade.

## O que foi descartado

- **Sarja procedural** (`twill.frag`): parecia fibra de carbono. Substituída por scan real de tecido + luz rasante.
- **Peças vetoriais**: substituídas por fotos reais a pedido do usuário; ficam só como fallback.
- **Seda/ondulação no look inteiro** (E03 "Seda"): bonito uma vez, enfeite na segunda. Distorce a foto da peça, o que conflita com a honestidade do produto. Não vai para produção.
- **Cormorant Garamond**: 1,2 MB e pouco ganho sobre Bodoni Moda. Fora.

## Problemas encontrados e corrigidos

- `getImageSampler(name)` lança `UnsupportedError` no Flutter web (CanvasKit e Skwasm, 3.50). Samplers ligados por índice com `setImageSampler`. Regra registrada na skill.
- `active` é palavra reservada em GLSL; renomeado.
- Overflow do seletor de tecido em 360 px; painel do Motion Lab em 360×640. Corrigidos e cobertos por teste.
- Alça da bolsa vetorial preenchida como meio-disco; peças grandes demais na mesa; prateleira cobrindo nomes na arara.

## Custo (honesto)

O medidor de quadro roda em Chrome headless com renderização por software (SwiftShader), então os números (E03: média 46–195 ms, pior ~215 ms) **não representam um celular**. Servem só para comparar: `fabric_light` lê a textura 5 vezes por pixel em tela cheia e é o mais caro. Não houve perfilamento em aparelho Android de entrada (não há Android SDK neste ambiente); isso é obrigatório antes de levar shaders para produção.
