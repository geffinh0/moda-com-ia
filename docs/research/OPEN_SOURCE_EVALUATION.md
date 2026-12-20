# Avaliação de projetos open-source

Acesso: **2026-12-20**. Método: APIs do PyPI, Hugging Face e pub.dev, `raw.githubusercontent.com` (LICENSE/README), `git clone --depth 1` (data do último commit). A rede da sessão bloqueou a API do GitHub, então **estrelas não foram verificadas** (são, de todo modo, sinal fraco). "Atividade" = último release/commit/`lastModified` no HF.

Legenda de decisão: **usar** · **adaptar** · **só estudar** · **rejeitar**.

## 1. Remoção de fundo (servidor, CPU)

| Candidato | Código | Pesos | Comercial | Atividade | Decisão |
|---|---|---|---|---|---|
| rembg — https://github.com/danielgatis/rembg | MIT | depende do modelo | sim, com modelo certo | v2.0.94, 2026-12-18 | **usar**, fixando o modelo. ⚠ O padrão atual do rembg é `bria-rmbg` (não comercial) — o adapter bloqueia `bria-*` |
| BiRefNet — https://huggingface.co/ZhengPeng7/BiRefNet | MIT | MIT | sim | 2026-12-19 | **usar** `birefnet-general-lite` (178 MB) como padrão |
| U²-Net / ISNet — https://github.com/xuebinqin/U-2-Net | Apache-2.0 | Apache-2.0 (licença do dataset DIS5K não verificada) | sim | — | **usar** como fallback leve (`isnet-general-use`, `u2netp`) |
| u2net_cloth_seg — https://github.com/levindabhi/cloth-segmentation | MIT | treinado em iMaterialist 2019 (termos não verificados) | incerto | — | **só estudar** |
| BRIA RMBG-1.4/2.0 — https://huggingface.co/briaai | — | "non-commercial" | **não** | 2026-11-16 | **rejeitar** |
| withoutbg — https://pypi.org/project/withoutbg | Apache-2.0 | Apache-2.0 | sim (modo local) | v1.6.0, 2026-11-21 | **adaptar/avaliar** (não usar a API em nuvem: LGPD) |
| transparent-background | MIT | pesos no Google Drive, licença não verificada | incerto | 2025-05-14 | **rejeitar** (PyTorch, licença incerta) |

## 2. Atributos de roupa (zero-shot)

| Candidato | Código | Pesos | Atividade | Decisão |
|---|---|---|---|---|
| Marqo-FashionSigLIP — https://huggingface.co/Marqo/marqo-fashionSigLIP | Apache-2.0 | Apache-2.0 | 2026-02-18 | **usar** (fase 2 do pipeline de visão; ~813 MB, CPU) |
| Marqo-FashionCLIP | Apache-2.0 | Apache-2.0 | 2024-10-12 | alternativa leve (~599 MB) |
| FashionCLIP — https://huggingface.co/patrickjohncyh/fashion-clip | MIT | MIT | 2024-09 | **só estudar** (viés documentado no card) |
| open_clip — https://pypi.org/project/open_clip_torch | MIT | — | v4.3.0, 2026-12-09 | **usar** como carregador quando o adapter CLIP for ativado |

Prompts em inglês mapeados para rótulos pt-BR; embeddings cacheados por peça.

## 3. Compatibilidade de looks

| Candidato | Licença | Decisão |
|---|---|---|
| Polyvore Outfits (Vasileva et al. 2018) — https://github.com/mvasil/fashion-compatibility | código BSD-3; dataset `cc-by-4.0` no HF, **mas imagens raspadas com copyright de terceiros** | **só estudar** — nada de imagens no produto ou treino comercial sem parecer jurídico |
| Polyvore (Han et al. 2017) — https://github.com/xthan/polyvore | Apache-2.0 (código); dataset sem licença explícita | **só estudar** |
| LightFM — https://github.com/lyst/lightfm | MIT | **rejeitar** (sem release desde 2023-03) |

**Decisão:** motor determinístico próprio (regras de ocasião/clima/cor + pesos configuráveis + feedback). Ver `docs/AI_PIPELINE.md`.

## 4. Paleta de cores

| Lib | Licença | Decisão |
|---|---|---|
| NumPy k-means próprio (sem dependência nova) | BSD-3 | **usar** — já temos NumPy; ~40 linhas |
| Pillow `quantize()` | MIT-CMU | **usar** para redução rápida |
| scikit-learn KMeans | BSD-3 | rejeitado *por ora* (dependência grande para um k-means) |
| colour-science | BSD-3 | só estudar — conversões sRGB→CIELAB implementadas localmente com fórmulas CIE |
| colorthief | BSD | **rejeitar** (abandonado, 2017) |
| Dart `material_color_utilities` | Apache-2.0 | candidato para análise de cor no cliente |
| Dart `palette_generator` | BSD-3 | **rejeitar** (descontinuado) |

## 5. Pacotes Flutter (pub.dev)

| Pacote | Licença | Versão/data | Decisão |
|---|---|---|---|
| go_router (flutter.dev) | BSD-3 | 18.2.1, 2026-12-14 | **usar** |
| flutter_riverpod (dash-overflow.net) | MIT | 3.5.0, 2026-11-06 | **usar** |
| dio (flutter.cn) | MIT | 5.11.1, 2026-09-04 | **usar** (interceptor de refresh, multipart) |
| image_picker (flutter.dev) | Apache-2.0/BSD-3 | 1.2.4, 2026-10-06 | **usar** |
| flutter_secure_storage | BSD-3 | 11.2.0, 2026-09-16 | **usar** para tokens (web é mais fraco — documentado) |
| cached_network_image (baseflow) | MIT | 4.1.2, 2026-12-16 | avaliar (URLs assinadas expiram: cache key por media id) |
| image_cropper | BSD-3 | 14.1.0, publicada 2026-12-20 | adiar (sem web desktop; versão do dia) |
| flutter_image_compress | MIT | 2.5.1 | adiar — o backend já normaliza; compressão no cliente na fase de hardening |
| flutter_chat_ui (flyer.chat) | Apache-2.0 | 2.12.0 | **só estudar** — chat próprio é simples e precisa de cards de look embutidos |
| google_fonts | BSD-3 | 9.0.0 | **adaptar** — fontes empacotadas como assets, sem download em runtime (privacidade/offline) |
| lucide_icons_flutter | MIT (ícones ISC) | 4.0.5, 2026-11-27 | **usar** |
| lucide_icons | ISC | 2023-06 | **rejeitar** (desatualizado) |

## 6. Skills do Claude Code (somente leitura/orientação; nenhum script de terceiros executado)

| Repo | Licença | Último commit | Uso |
|---|---|---|---|
| https://github.com/anthropics/skills (`frontend-design`, `webapp-testing`) | Apache-2.0 | 2026-12-04 | **usar** `frontend-design` como guia estético |
| https://github.com/flutter/skills | BSD-3 | 2026-12-18 | **usar** (arquitetura, testes de widget, layout responsivo, i18n) |
| https://github.com/trailofbits/skills | CC BY-SA 4.0 | 2026-12-10 | **usar** como checklist de segurança (sem copiar texto) |
| https://github.com/jeffallan/claude-skills | MIT | 2026-12-20 | só estudar (fastapi/postgres/security) |
| https://github.com/obra/superpowers | MIT | 2026-12-11 | só estudar (TDD, verificação antes de concluir) |
| travisvn / ComposioHQ awesome-claude-skills | não verificada | 2026 | só descoberta |

Lacuna: nenhuma skill de acessibilidade verificada — seguimos WCAG 2.2 e Flutter Semantics diretamente.

## 7. Runtime de LLM

| Candidato | Licença | Decisão |
|---|---|---|
| llama.cpp — https://github.com/ggml-org/llama.cpp | MIT | **usado** no benchmark local do Qwen2.5-1.5B (mesmo GGUF oficial). Serve `/v1/chat/completions` com `response_format` json_schema |
| Ollama / vLLM | MIT / Apache-2.0 | compatíveis com o mesmo adapter OpenAI-compatível; ver `AI_PROVIDER_COMPARISON.md` |
