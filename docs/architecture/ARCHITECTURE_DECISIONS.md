# Registro de decisões (ADR)

Formato curto: contexto → decisão → consequências. Status entre colchetes.

## ADR-001 Flutter para o app [aceita]
Brief prefere mobile-first com Flutter; um código para Android, iOS e Web (útil para testes e demonstração). Flutter 3.50 com `material_ui` (Material desacoplado). Consequência: build iOS exige macOS (não validado neste ambiente).

## ADR-002 FastAPI + PostgreSQL + SQLAlchemy síncrono [aceita]
Equipe pequena, tipagem com Pydantic, OpenAPI automático. Síncrono porque o banco é rápido e o tempo é dominado pelo LLM (com timeout). Reavaliar async se houver muitas chamadas externas simultâneas.

## ADR-003 Autenticação própria (JWT curto + refresh opaco rotativo) [aceita, revisitar]
Evita custo e transferência internacional de um provedor de identidade no MVP. Access 15 min, refresh 30 dias com rotação e revogação da família em reuso; argon2id. Pendências: verificação de e-mail, recuperação de senha, MFA, login social — considerar provedor gerenciado se o escopo crescer.

## ADR-004 Row-Level Security como segunda camada [aceita]
Filtro por `user_id` nos serviços pode falhar por erro humano; RLS com `FORCE` garante isolamento no banco. `app.user_id` com escopo de transação. Exige papel sem `BYPASSRLS` (verificado na inicialização em produção).

## ADR-005 Motor de looks determinístico; LLM só redige [aceita]
Benchmark do Qwen2.5-1.5B: 0/5 em classificação de intenção, 80% de JSON válido, ~12 s em CPU. Decisão: regras ponderadas, transparentes e testáveis decidem; o LLM recebe fatos e redige; validação de aterramento e completude; fallback por regras. Pesos expostos na API.

## ADR-006 Intenção do chat por regras pt-BR [aceita]
Consequência do ADR-005. Lista de padrões testada (ex.: "sem comprar" não é pedido de compra). Trocar por modelo maior só com nova medição.

## ADR-007 Selfie processada no aparelho [aceita]
Amostras de cor do rosto podem revelar origem racial (dado sensível na LGPD). O app envia apenas códigos de cor; a imagem não sai do aparelho. Consequência: precisão depende da luz e dos toques; confiança limitada a "média" e correção manual disponível.

## ADR-008 Análise de peça heurística e local [aceita]
Visão por modelos externos implicaria custo e transferência internacional de fotos (Res. ANPD 19/2024). MVP: cores e estampa por pixels (k-means CIELAB), sem categoria. Interface pronta para provedor melhor (ex.: Qwen3-VL-2B, Apache-2.0) após decisão de privacidade/custo.

## ADR-009 Recorte de fundo opcional e com controle de licença [aceita]
`rembg` (MIT) com `birefnet-general-lite` (MIT); modelos `bria-*` (não comerciais) bloqueados no código. Desligado por padrão (CPU/memória).

## ADR-010 Clima: MET Norway por padrão [proposta — requer liberar rede]
Open-Meteo é gratuito só para uso não comercial. MET Norway é gratuito para uso comercial com atribuição, User-Agent e cache. Coordenadas arredondadas a 0,1° (~11 km); cidade por lista local de capitais. Implementado e testado com respostas simuladas; chamada real bloqueada pela rede deste ambiente.

## ADR-011 Tamanho só com tabela real com proveniência [aceita]
Normas ABNT são voluntárias e pagas; plus-size não tem padrão. Nunca inventar tabela. Importação exige fonte, data e nota de permissão. Tabela fictícia apenas em `DEMO_MODE`.

## ADR-012 Armazenamento local com URLs assinadas [aceita para dev, trocar em produção]
Interface `Storage` permite trocar por S3-compatível. URLs HMAC de 5 min evitam links permanentes.

## ADR-013 Fontes e ícones embarcados [aceita]
Instrument Serif + DM Sans (OFL) e Lucide (ISC) empacotados; nenhuma chamada a CDNs de fontes em tempo de execução (privacidade e funcionamento offline).
