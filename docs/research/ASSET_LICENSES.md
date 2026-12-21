# Licenças de ativos e dependências

Verificado em 2026-12-21 a partir dos arquivos `LICENSE`/metadados dos pacotes instalados (não de memória). Revisar a cada atualização de dependência.

## Ativos incluídos no repositório

| Ativo | Origem | Licença | Obrigações |
|---|---|---|---|
| Instrument Serif (Regular, Italic) | github.com/google/fonts (`ofl/instrumentserif`) | SIL OFL 1.1 | Texto da licença distribuído (`app/assets/fonts/OFL-InstrumentSerif.txt`) e registrado no `LicenseRegistry` (tela "Licenças de código aberto"). Não vender a fonte isoladamente. |
| DM Sans (variável) | github.com/google/fonts (`ofl/dmsans`) | SIL OFL 1.1 | Idem (`OFL-DMSans.txt`). |
| Ícones Lucide (via `lucide_icons_flutter`) | lucide.dev | ISC (ícones) / MIT (pacote) | Aviso de copyright — exibido pela página de licenças do Flutter. |
| Imagens das peças de demonstração | Geradas por `backend/scripts/seed_demo.py` (silhuetas sintéticas) | Próprias | Nenhuma. Não há fotos de pessoas nem imagens de terceiros. |
| Tabela "Marca Demonstração" | Fictícia, criada no seed | Própria | Marcada `status=demo`; só aparece com `DEMO_MODE=true`. |

O app (`app/`) não usa imagens de banco de imagens. O protótipo `lab/couture_lab` usa fotos da API oficial do Unsplash (Unsplash License) e texturas CC0 do Poly Haven, com créditos por arquivo em `lab/couture_lab/assets/CREDITS.md`; o *Unsplash Lite Dataset* não foi usado porque seus termos proíbem publicar as imagens. Antes de usar, ver restrições registradas em `RESEARCH_REGISTER.md` (proibição de compilar coleções/treinar modelos em alguns termos).

## Backend (Python)

| Pacote | Versão | Licença |
|---|---|---|
| fastapi | 0.168.3 | MIT |
| uvicorn | 0.58.0 | BSD-3-Clause |
| SQLAlchemy | 2.1.10 | MIT |
| alembic | 1.20.1 | MIT |
| psycopg (+binary) | 3.3.10 | **LGPL-3.0-only** — uso como biblioteca dinâmica não modificada é compatível com software proprietário; se modificado, publicar as modificações da biblioteca. |
| pydantic / pydantic-settings | 2.14.4 / 2.16.4 | MIT |
| argon2-cffi | 25.1.0 | MIT |
| PyJWT | 2.15.1 | MIT |
| Pillow | 13.0.0 | MIT-CMU (HPND) |
| NumPy | 2.5.5 | BSD-3-Clause (+ 0BSD, MIT, Zlib em partes) |
| httpx | 0.29.0 | BSD-3-Clause |
| python-multipart | 0.0.37 | Apache-2.0 |
| email-validator | 2.4.0 | Unlicense |
| pytest / ruff (dev) | 9.2.0 / 0.17.8 | MIT / MIT |
| rembg (opcional) | ≥2.0.60 | MIT — **modelos têm licenças próprias**: `birefnet-*` (MIT) liberado; `bria-rmbg` (CC BY-NC 4.0, não comercial) bloqueado no código. |

## App (Dart/Flutter)

| Pacote | Versão | Licença |
|---|---|---|
| Flutter SDK / material_ui | 3.50.3 / 1.x | BSD-3-Clause |
| dio | 5.11.1 | MIT |
| flutter_riverpod / riverpod | 3.5.0 | MIT |
| go_router | 18.2.1 | BSD-3-Clause |
| flutter_secure_storage | 11.2.0 | BSD-3-Clause |
| image_picker | 1.2.4 | BSD-3-Clause |
| intl | 0.20.3 | BSD-3-Clause |
| lucide_icons_flutter | 4.0.5 | MIT (ícones ISC) |

## Modelos e serviços

| Item | Licença / termos | Status |
|---|---|---|
| Qwen2.5-1.5B-Instruct (GGUF q4_k_m) | Apache-2.0 | Usado no benchmark local; é o modelo que a VPS já roda. O arquivo `.gguf` não é versionado. |
| llama.cpp | MIT | Usado só para o benchmark local. |
| MET Norway Locationforecast | Dados CC BY 4.0 / NLOD; uso comercial gratuito com User-Agent identificado e cache | Implementado (padrão recomendado). Atribuição exibida no app. |
| Open-Meteo | Gratuito só para uso não comercial; comercial exige plano pago | Implementado como opção; não usar em produção comercial sem assinatura. |
| Qwen2.5-VL-3B | Licença Qwen Research (não comercial) | **Não usar.** |
| Marqo-FashionSigLIP | Apache-2.0 | Candidato futuro (busca visual), não integrado. |
| Polyvore Outfits | Uso acadêmico | **Não usar** em produto. |
