# Registro de pesquisa

Acesso de todas as fontes: **2026-12-20**. "Verificado" = página oficial lida; "busca" = só resumo/trecho de busca (host oficial bloqueado). Detalhes por área em `OPEN_SOURCE_EVALUATION.md` e `AI_PROVIDER_COMPARISON.md`.

## Tamanhos de roupa no Brasil

| Fato | Status | Fonte | Decisão influenciada |
|---|---|---|---|
| NBR 16933 (dez/2021): primeira referência de medidas femininas, baseada no SIZEBr (Senai Cetiqt) com participação da ABPS | busca | https://www.correio24horas.com.br/brasil/abnt-publica-norma-para-definir-tamanho-de-roupas-femininas-1221 | Tamanho sempre por medidas em cm |
| NBR 16060 (2012): masculina; NBR 13377 (1995) revogada | busca | https://www.target.com.br/produtos/normas-tecnicas/42553/... | — |
| Normas ABNT de tamanho são **voluntárias**; Inmetro fiscaliza só a indicação de tamanho na etiqueta | busca | https://www.gov.br/inmetro/pt-br/centrais-de-conteudo/publicacoes/cartilhas/textil.pdf | Não existe conversão universal; cada marca tem sua tabela |
| Normas ABNT são pagas e protegidas | busca | idem | **Não** reproduzimos tabelas NBR no app |
| Plus size (G1–G4, 44–62) **sem equivalência padronizada** (ex.: G1 = 46/48 numa marca, 48 ou 50/52 noutras) | busca | https://melhorenvio.com.br/blog/ecommerce-e-marketplace/tabela-de-medidas/ | Rótulos nunca convertidos entre marcas; faixas sem teto artificial |
| Lei 9.610/98 art. 8º: dados/informações de uso comum não são protegidos; compilações protegem seleção/organização | verificado | https://planalto.gov.br/ccivil_03/LEIS/L9610.htm | Curadoria manual com proveniência, layout próprio, checagem de termos por site |

## LGPD

| Fato | Status | Fonte | Decisão |
|---|---|---|---|
| Art. 5º II: dado biométrico é sensível; foto vira biometria quando processada para identificar/autenticar | verificado (lei) / busca (ANPD) | https://planalto.gov.br/ccivil_03/_ato2015-2018/2018/lei/L13709compilado.htm | Selfie tratada **como sensível por precaução**: consentimento específico (art. 11, I) |
| ANPD ainda consolidando critérios de biometria (Tomada de Subsídios 01/2025, NT 23/2025) | busca | https://www.gov.br/participamaisbrasil/ts-dados-biometricos | Análise de cor **no aparelho**: a selfie não é enviada ao servidor |
| Art. 18/19: acesso, correção, portabilidade, eliminação; resposta completa em até 15 dias | verificado | lei | Endpoints de exportação e exclusão imediatos |
| Res. CD/ANPD 19/2024: transferência internacional exige cláusulas-padrão ANPD (prazo terminou 23/08/2025) | busca | https://www.mayerbrown.com/pt/insights/publications/2025/08/... | Nenhum provedor estrangeiro ativado por padrão; decisão do usuário/jurídico |
| Res. CD/ANPD 15/2024: comunicar incidente em 3 dias úteis | busca | https://www.mattosfilho.com.br/unico/regulamento-incidente-seguranca/ | Runbook em `PRIVACY_AND_SECURITY.md` |

Isto é orientação de engenharia, **não parecer jurídico**.

## Acessibilidade

| Fato | Status | Fonte |
|---|---|---|
| WCAG 2.2 2.5.8 (AA): alvo ≥ 24×24 px | verificado | https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html |
| 2.4.11 (AA): foco não pode ficar totalmente encoberto | busca | https://w3.org/WAI/standards-guidelines/wcag/new-in-22/ |
| Android 48×48 dp; iOS 44×44 pt | busca | https://support.google.com/accessibility/android/answer/7101858 |
| Contraste 4,5:1 (texto), 3:1 (texto grande e componentes) | conhecimento de WCAG 2.x; checado por script em `docs/DESIGN_SYSTEM.md` | — |

Decisão: alvos mínimos de 48 dp no app.

## Coloração pessoal

| Fato | Status | Fonte | Decisão |
|---|---|---|---|
| Não há estudo revisado por pares que valide sistemas sazonais (4/12/16 estações) | busca | https://en.wikipedia.org/wiki/Color_analysis | Resultado chamado de **"direção preliminar"**, nunca diagnóstico |
| ITA° = arctan((L*−50)/b*)·180/π (Chardon et al., 1991) | busca | https://pubmed.ncbi.nlm.nih.gov/17651167/ | Usado para profundidade (claro/escuro) |
| ITA sozinho é incompleto; combinar com ângulo de matiz h* | verificado (preprint) | https://arxiv.org/pdf/2309.05148 | Subtom por h* |
| Smartphones erram ΔE 1,8–6,6 vs ColorChecker; calibração reduz erro | busca | https://pmc.ncbi.nlm.nih.gov/articles/PMC7662536 | Referência branca (papel) para balanço de branco; confiança cai sem ela |
| Distância/ângulo alteram CIELAB medido | busca | https://pmc.ncbi.nlm.nih.gov/articles/PMC10247498 | Instruções de captura |

## Mercado (sem dados de disposição a pagar encontrados)

Concorrentes na App Store BR: Whering (grátis), Acloset, Stylebook (compra única ~US$4,99), Alta Daily, Resolva, Styllo, My Best Colors, GoStyle. E-commerce BR 2025 ≈ R$235,5 bi (ABComm via Mundo do Marketing); moda é o maior segmento no 1º sem./2026 (R$19,3 bi, Confi via CNN Brasil). **Não encontramos dado confiável de disposição a pagar** — preços finais ficam para validação com usuários.

## Hipóteses (não verificadas)

- O endpoint da VPS é servido por llama.cpp, Ollama ou vLLM — a confirmar com `scripts/probe_llm.py`.
- Latência na VPS similar ao benchmark local — depende do hardware da VPS.
