# QA visual, acessibilidade e testes do Couture Lab

## Loop de revisão

1. `flutter build web --release` e servir `build/web`.
2. Capturas com Playwright em 390×844 (DPR 2) de cada experimento e das interações (arrastar, foco, trocar aba).
3. Olhar cada captura com as 9 perguntas da skill (`.claude/skills/flutter-autoral/references/review.md`).
4. Corrigir, rodar testes, capturar de novo.

Defeitos achados assim: alça da bolsa vetorial, peças grandes demais, sarja com cara de fibra de carbono, flat lay espalhado demais, prateleira cobrindo nomes, texto de combinações sobre a camisa, escala da amostra de lã. Todos corrigidos.

## Acessibilidade

- Alvos de toque ≥ 48 dp (teste `meetsGuideline(androidTapTargetGuideline)`).
- Todo gesto tem caminho por toque e ação semântica (E02: Levar ao look, Por cima, Maior, Menor; E06: tocar no slot e depois na peça).
- Movimento reduzido: `CoutureMotion.of(context)` encurta durações; testado.
- Contraste: latão e terracota têm derivados para texto (ver direção de arte). Taupe nunca é texto.
- Pendente: leitura com TalkBack/VoiceOver em aparelho; escala de fonte 200%.

## Testes automatizados (`lab/couture_lab/test/lab_test.dart`, 21)

Modelo de look; índice lista os seis experimentos; cada experimento em 360×640 e 390×844 sem exceção nem overflow; movimento reduzido; troca por toque na arara; "Levar ao look" na mesa; alvos de toque; decodificação e aspecto de todas as fotos e texturas.
