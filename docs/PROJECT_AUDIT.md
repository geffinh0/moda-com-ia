# Auditoria do projeto e do ambiente

Data: 2026-12-20/21. Executada no início do trabalho, conforme a seção 19 do brief.

## Repositório

`geffinh0/moda-com-ia` estava **vazio** (nenhum commit). Não havia código, configuração, segredos nem arquivos sensíveis a preservar. Todo o conteúdo atual foi criado nesta sessão, na branch `claude/eloquent-bohr-w8dndj`.

## Ambiente de desenvolvimento (contêiner na nuvem)

| Item | Encontrado | Ação |
|---|---|---|
| CPU / RAM | 4 vCPU, 15 GB | suficiente para Qwen 1.5B quantizado em CPU |
| Python | 3.13 | venv em `.venv` |
| PostgreSQL | 16 instalado, parado | iniciado; papel `stylist` sem superusuário; bancos `stylist_dev` e `stylist_test` |
| Docker | daemon indisponível | Compose documentado em DEPLOYMENT, não executado aqui |
| Flutter / Dart | 3.50.3 / 3.14.3 | Material desacoplado (`material_ui`) adotado |
| Navegador | Chromium + Playwright | capturas e testes de fluxo do build web |
| Rede | proxy com lista de permissões | GitHub, registries de pacotes e Google Fonts liberados; `api.met.no` e `api.open-meteo.com` inicialmente bloqueados → liberados no ambiente com aprovação (2026-12-21) |
| GitHub | escopo restrito ao repositório | releases de terceiros bloqueados → llama.cpp compilado do código-fonte |

## Integração com o Qwen da VPS

O brief informa que a VPS roda Qwen 2.5 1.5B Instruct, mas **o endpoint não foi fornecido** e não há credenciais no ambiente. Nada foi presumido sobre a VPS. Evidência coletada localmente:

- Compilado `llama-server` (llama.cpp, MIT) e baixado `qwen2.5-1.5b-instruct-q4_k_m.gguf` (Apache-2.0) do Hugging Face.
- Benchmark em `research/QWEN_BENCHMARK.md` (dados brutos versionados): JSON 8/10 válido, mediana 12,6 s; intenção 0/5; chat curto 1,7 s; 4 simultâneas 0,87 s.
- O backend fala com qualquer endpoint OpenAI-compatível. Teste de ponta a ponta com o servidor local: chat e explicação geraram textos válidos e aterrados.
- Para validar a VPS: `python -m scripts.probe_llm` detecta o runtime (Ollama, llama.cpp, vLLM), modelos e latência, com `LLM_BASE_URL`/`LLM_API_KEY` configurados no backend.

## Skills e ferramentas avaliadas

Repositórios clonados e lidos (anônimo, somente leitura): `anthropics/skills` (frontend-design), `flutter/skills`, `trailofbits/skills` (CC BY-SA — referência, nada copiado), entre outros listados em `research/OPEN_SOURCE_EVALUATION.md`. Nenhum código de terceiros foi copiado para o projeto; licenças de dependências em `research/ASSET_LICENSES.md`.

## Riscos identificados na auditoria

1. Endpoint e capacidade real da VPS desconhecidos (latência em produção pode ser pior que a local).
2. Clima indisponível neste ambiente (rede) — resolvido ao liberar os hosts.
3. Ausência de tabelas de tamanho reais com permissão de uso.
4. Revisão jurídica (LGPD, termos, política) não realizada.
5. Build iOS não validável sem macOS.
