# Couture Lab — experimentos

Projeto Flutter isolado em `lab/couture_lab/` (não toca o app em `app/`). Serve para validar a direção visual **Digital Couture** antes de redesenhar qualquer tela. Cada experimento responde a uma pergunta, mostrada no topo da tela.

Rodar: `cd lab/couture_lab && flutter run -d chrome` (ou `flutter build web` e servir `build/web`). `?e=N` abre o experimento N direto.

| # | Experimento | Pergunta | Técnica |
|---|---|---|---|
| 01 | Creative Canvas | Um único Canvas compõe o "cartão do dia" como mesa de corte, não como card? | `CustomPainter` com textura de nogueira real + glaze Deep Forest, numeral "21" em Bodoni atrás das peças com contorno por cima, linhas de molde animadas por `PathMetrics`, janela circular com scan de lã. |
| 02 | Gesture Lab | Montar o look com as mãos é mais claro que com botões? Todo gesto tem caminho por toque? | `onScale` (arrastar + pinça), fling com atrito por `Ticker`, long-press traz à frente, encaixe por slot que empurra a peça conflitante. Barra de ações por toque e `customSemanticsActions` equivalentes. |
| 03 | Shader Lab | Quais efeitos de GPU falam de roupa em vez de enfeitar? Quanto custam? | 3 fragment shaders: `fabric_light` (luz rasante sobre scan real), `cut_transition` (troca de look como corte de tesoura), `silk_ripple` (ondulação a partir do toque). Medidor de quadro na tela. |
| 04 | Motion Lab | O movimento explica o look? | `SpringSimulation` no arrasto lateral, montagem escalonada a partir da posição de cada slot, foco que dá o palco a uma peça. Respeita "reduzir movimento". |
| 05 | Editorial Lab | Tipografia de revista funciona em tela de celular sem virar decoração? | 3 páginas: texto atrás das peças, janela em arco com flat lay, recorte com nome vertical. Paralaxe por `ScrollController`. Alterna Bodoni / Instrument Serif / Cormorant. |
| 06 | Interactive Wardrobe | Look na mesa e guarda-roupa na arara é melhor que card + grade? | Fundo de closet real desfocado, arara com cabides reais, prateleira de nogueira para calçados e bolsa, `DragTarget` para trocar peça, combinações alternativas calculadas. |

## Assets

Todas as peças são **fotos reais** recortadas (Unsplash License, via API oficial) e as superfícies são **scans reais** (Poly Haven, CC0). Créditos arquivo por arquivo em `lab/couture_lab/assets/CREDITS.md`. As formas vetoriais de `garments.dart` ficam só como fallback se uma imagem falhar.

## Verificação

- `flutter analyze`: sem problemas.
- `flutter test`: 21 testes (modelo de look, cada experimento em 360×640 e 390×844 sem exceção nem overflow, movimento reduzido, caminho por toque na arara e na mesa, alvos ≥ 48 dp, todas as imagens decodificam com o aspecto declarado).
- `flutter build web --release`: ok. Capturas em `docs/lab/screenshots/`.
