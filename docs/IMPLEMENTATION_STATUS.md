# Estado da implementação

Atualizado em 2026-12-21. Branch `claude/eloquent-bohr-w8dndj`.

## Fases

| Fase | Conteúdo | Estado |
|---|---|---|
| 0 | Auditoria, pesquisa (tecnologias, licenças, LGPD, tamanhos, clima, concorrentes), benchmark do Qwen | concluída |
| 1 | Backend: modelos, migrações, RLS, autenticação, guarda-roupa, motor de looks, stylist, cor, tamanhos, clima, privacidade, testes | concluída (66 testes) |
| 2 | App Flutter: design system, 5 abas, onboarding, todas as telas do MVP, testes | concluída (8 testes + fluxos E2E no build web) |
| 3 | Integrações reais: clima (feito), VPS do Qwen, tabelas de tamanho de marcas | **parcial** — Qwen da VPS e tabelas dependem de insumos (abaixo) |
| 4 | Endurecimento para produção: storage de objetos, Redis, recuperação de senha, verificação de e-mail, monitoramento, revisão jurídica, Dockerfile | não iniciada |
| 5 | Lojas (Android/iOS), beta fechado com usuários reais | não iniciada |

## Pronto e verificado

Ver [TESTING.md](TESTING.md) para a evidência. Resumo: contas com sessão segura; onboarding; guarda-roupa com foto (EXIF removido, sugestões marcadas) ou manual; looks do dia explicáveis com troca, feedback e salvamento; chat do stylist aterrado no guarda-roupa; coloração com selfie no aparelho; assistente de tamanho honesto; exportação e exclusão de conta; RLS no banco.

## Parcial / limitações conhecidas

- **Clima**: MET Norway verificado com dados reais em 2026-12-21 (rede liberada no ambiente). Open-Meteo implementado, testado só com respostas simuladas. Lista de cidades cobre apenas as 27 capitais.
- **Qwen**: validado com o mesmo modelo rodando localmente em CPU (respostas em 5–19 s). A VPS real não foi testada.
- **Tamanhos**: não há nenhuma tabela real de marca; só a fictícia de demonstração.
- **Análise de peça**: só cores e estampa (heurística); categoria sempre informada pela pessoa.
- **Coloração**: precisão não validada com pessoas reais; confiança limitada a "média" por desenho.
- **Contas**: sem recuperação de senha, verificação de e-mail ou MFA.
- **Infra**: storage local, rate limit em memória, sem Dockerfile validado. CI (GitHub Actions) passando: backend com Postgres 16 e papel sem superusuário + Flutter analyze/test (run 50702792810).
- **Plataformas**: só o build web foi executado; Android/iOS não compilados aqui.
- **Licença do repositório**: não definida.

## Decisões que dependem de você

1. **Endpoint da VPS do Qwen** — URL e chave para eu rodar `scripts/probe_llm.py` e medir latência/capacidade reais. A chave deve ser cadastrada como segredo do ambiente, nunca colada no chat.
2. **Provedor de clima em produção**: MET Norway (grátis, com atribuição e User-Agent com contato real — preciso de um e-mail/site de contato do produto) ou Open-Meteo comercial (≈ US$ 29/mês).
3. **Tabelas de tamanho**: quais marcas priorizar e como obter permissão de uso (parceria, dados públicos com autorização ou tabelas enviadas pelas marcas).
4. **Análise de peças por modelo de visão** (categoria automática): local (Qwen3-VL-2B, Apache-2.0, exige GPU/CPU forte) ou API externa (custo + transferência internacional de fotos, exige base legal e aviso).
5. **Revisão jurídica** de termos, política de privacidade e tratamento de amostras de cor como dado sensível; definição do encarregado (DPO).
6. **Hospedagem e domínio** para beta (VPS atual ou outro provedor), armazenamento de objetos e e-mail transacional (recuperação de senha).
7. **Licença** do código deste repositório.
