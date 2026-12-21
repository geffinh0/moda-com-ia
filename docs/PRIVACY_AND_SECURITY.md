# Privacidade e segurança

Base legal e contexto: LGPD (Lei 13.709/2018), Resolução CD/ANPD nº 15/2024 (comunicação de incidentes) e nº 19/2024 (transferência internacional). Este documento descreve o que o software faz; **não substitui revisão jurídica** (pendente, ver decisões em IMPLEMENTATION_STATUS).

## Dados tratados

| Dado | Finalidade | Base / controle | Retenção |
|---|---|---|---|
| E-mail, senha (hash argon2id) | Conta | Execução de contrato | Até excluir a conta |
| Perfil de estilo, cidade | Personalizar looks e clima | Execução de contrato | Até excluir |
| Fotos de roupas | Guarda-roupa e análise de cor da peça | Consentimento `garment_image_processing` | Até apagar a peça/foto; uploads não salvos: 24 h |
| Amostras de cor do rosto (hex) | Paleta de coloração | Consentimento `color_analysis`; tratado **como dado sensível** por cautela (pode revelar origem racial) | Até apagar a análise |
| Medidas corporais | Sugestão de tamanho | Opcional, privadas | Até remover |
| Textos de conversa com o stylist | Histórico e resposta | Execução de contrato; LLM só com consentimento `ai_text_processing` | Até apagar conversa/conta |
| Logs técnicos | Operação e segurança | Legítimo interesse | Sem corpo de requisição, sem query string, sem fotos, sem medidas |

## Compromissos implementados

- **Selfie nunca é enviada**: só os códigos de cor tocados pela pessoa.
- **Nenhuma inferência** de gênero, saúde, etnia ou características corporais a partir de fotos. A análise de peça só lê cores de pixels.
- Fotos não são usadas para treinar modelos (não há pipeline de treino).
- EXIF/GPS removido de toda imagem recebida.
- Mídia servida só por URL assinada com expiração curta (5 min; exportação: 1 h).
- Consentimentos **por finalidade**, versionados (`CURRENT_CONSENT_VERSION`), revogáveis na tela Privacidade. Revogar bloqueia novos usos (API responde `403 consent_required`).
- Exportação (JSON com perfil, peças, looks, conversas, consentimentos; sem hash de senha) e **exclusão de conta** com confirmação digitada ("EXCLUIR"), que apaga arquivos e dados em cascata. A auditoria guarda só um identificador com hash.
- Medidas exibidas com aviso: usadas apenas para comparar com tabelas, nunca para comentar o corpo.

## Controles de segurança

| Ameaça | Controle |
|---|---|
| Acesso a dados de outra pessoa (IDOR) | Filtro por `user_id` em todo serviço **e** Row-Level Security no PostgreSQL (`FORCE`), com `app.user_id` por transação. Teste dedicado prova o bloqueio mesmo sem filtro na consulta. |
| Papel do banco que ignora RLS | API recusa iniciar em produção se o papel for superusuário/`BYPASSRLS`; `/health` expõe `row_level_security_effective`. |
| Roubo de sessão | Access token JWT de 15 min; refresh token opaco (só o hash é salvo), rotação a cada uso e **revogação da família inteira** ao detectar reuso. Tokens no app em `flutter_secure_storage`. |
| Força bruta | Limite por IP e, no login, também por e-mail; verificação dummy de hash para não vazar existência de conta por tempo de resposta. |
| Upload malicioso | Decodificação real, tipos permitidos, tamanho máximo, recodificação, nomes gerados pelo servidor, proteção contra path traversal no armazenamento. |
| URLs de mídia adulteradas | Assinatura HMAC + expiração; teste cobre adulteração. |
| Vazamento do endpoint do modelo | Só o backend conhece `LLM_BASE_URL`/`LLM_API_KEY`. |
| Respostas de IA inventadas | Saída estruturada + validação de aterramento + fallback por regras. |
| Cabeçalhos | `X-Content-Type-Options`, `Referrer-Policy`, `X-Frame-Options`, `Cache-Control: no-store` em respostas da API; CORS restrito por configuração. |
| Segredos | Somente via variáveis de ambiente; `.env.example` só com placeholders; produção recusa placeholders de desenvolvimento. |

Limitações conhecidas: rate limit em memória (um processo) — usar Redis com várias instâncias; armazenamento local de arquivos — migrar para objeto (S3 compatível) com criptografia em repouso antes de produção; sem MFA; sem verificação de e-mail.

## Runbook de incidente (resumo)

1. **Conter**: revogar credenciais expostas (`JWT_SECRET` → invalida todos os access tokens; `STORAGE_SIGNING_SECRET` → invalida URLs), bloquear acesso, preservar logs.
2. **Avaliar**: quais dados, quantos titulares, se há dado sensível (amostras de cor, medidas), risco ou dano relevante.
3. **Comunicar**: se houver risco ou dano relevante, comunicar a ANPD e os titulares no prazo da Resolução CD/ANPD nº 15/2024 (3 dias úteis a partir do conhecimento, salvo exceções da norma), com o conteúdo mínimo exigido.
4. **Registrar**: manter registro do incidente por no mínimo 5 anos, mesmo quando não comunicado.
5. **Corrigir e revisar**: causa raiz, testes de regressão, atualização deste documento.

O encarregado (DPO) e o canal de atendimento ao titular ainda precisam ser definidos pelo controlador.
