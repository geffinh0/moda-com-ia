# Avaliação de dependências visuais

Dados de pub.dev consultados em 2026-12-21. Nenhum destes pacotes foi instalado no app; o Lab usa só `material_ui`. Critério do projeto: não instalar por curiosidade, licença compatível, manutenção ativa, ganho que não se obtém com Flutter puro.

| Pacote | Versão | Licença | Observação | Decisão |
|---|---|---|---|---|
| rive | 0.14.11 | MIT | Depende de `rive_native` (binários nativos) | Adiar: só se houver animação de personagem/ilustração que Canvas não resolva |
| flutter_animate | 4.5.2 | BSD | Última publicação 2024-11 | Não: o Lab fez tudo com `AnimationController`/simulações |
| animations | 3.0.0 | BSD | Depende de `material_ui` | Talvez, para transições de contêiner entre telas |
| flutter_staggered_grid_view | 0.8.0 | MIT | 160 pontos | Não por ora: a direção evita grade |
| phosphor_flutter | 2.1.0 | MIT | 55/160 pontos, parado desde 2024 | Não |
| lucide_icons_flutter | 4.0.5 | MIT | 160 pontos; já usado no app | Manter |
| cached_network_image | 4.1.2 | MIT | Cache de fotos das peças do usuário | Sim, quando as fotos vierem do backend |
| flutter_svg | 2.6.0 | MIT | | Só se houver ícones próprios em SVG |
| flutter_image_compress | 2.5.1 | MIT | Reduzir foto antes do upload | Avaliar na tela de cadastro de peça |
| forui | 0.28.1 | MIT/OFL | Kit de componentes | Não: troca um template por outro |
| flutter_shaders | 0.1.5 | BSD | Utilitários de shader | Não: o necessário está no SDK |

## Ferramentas fora do app

- `rembg` + modelo `birefnet-general-lite` (MIT) para recortar fotos no backend, já previsto em `backend/requirements-rembg.txt`.
