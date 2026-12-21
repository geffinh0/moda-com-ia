# Especificação de produto — Release 1 (MVP)

## Proposta

"Vista-se melhor com o que você já tem — e compre com mais segurança quando precisar." Para pessoas no Brasil que querem decidir rápido o que vestir, aproveitar o próprio guarda-roupa e acertar tamanho, com atenção especial a corpos que a moda costuma tratar como exceção (plus-size é padrão de primeira classe).

## Princípios (inegociáveis)

1. **Só o que é real**: looks apenas com peças cadastradas; tamanho apenas com tabela real e fonte; nada de respostas simuladas.
2. **Explicável**: todo look diz por que funciona e o que não foi considerado (ex.: clima indisponível).
3. **A pessoa decide**: sugestões de IA são marcadas e confirmadas; paleta de cor pode ser corrigida.
4. **Privacidade por padrão**: consentimento por finalidade; selfie não sai do aparelho; exportar e excluir a qualquer momento.
5. **Sem julgamento de corpo** e sem inferências de gênero, saúde ou etnia.
6. **Sem anúncios disfarçados**: lacunas do guarda-roupa são tipos de peça, não produtos.

## Funcionalidades do MVP

| # | Funcionalidade | Critérios de aceite | Estado |
|---|---|---|---|
| 1 | Conta e onboarding | cadastro com aceite de termos; 6 etapas puláveis (objetivos, rotina, estilo, caimento/conforto, cores, cidade); editável depois | pronto |
| 2 | Guarda-roupa digital | cadastro manual em ~20 s; com foto: EXIF removido, cores/estampa sugeridas e marcadas; busca, filtros (categoria, favoritas, lavar, paradas 60 d, arquivadas), ordenação; detalhe com lavanderia, "usei hoje", histórico, arquivar, apagar foto/peça | pronto |
| 3 | "O que vestir hoje?" | escolha de ocasião; até 3 looks com motivos; clima quando disponível (e aviso quando não); salvar, "vou usar", trocar peça, outro look, opinar, explicação por IA opcional | pronto (clima real verificado com MET Norway) |
| 4 | Stylist (chat) | responde com looks do guarda-roupa real; mostra em que se baseou e se o texto é de IA ou regras; não inventa peças | pronto |
| 5 | Coloração | consentimento; amostras tocadas na selfie no aparelho; paleta com confiança ≤ média e limitações; corrigir/apagar | pronto (precisão a validar com usuários) |
| 6 | Assistente de tamanho | só com tabela verificada; status honestos; fonte e data exibidas; medidas opcionais com instrução de medição | pronto no código; **sem tabelas reais de marcas** (pendente de fonte/permissão) |
| 7 | Perfil e privacidade | consentimentos revogáveis, exportação JSON, exclusão com confirmação, licenças | pronto |

## Fora do MVP (registrado)

Recuperação de senha e verificação de e-mail · notificações · busca visual por similaridade · try-on virtual · marketplace/afiliados · login social · modo offline completo · análise de peça por modelo de visão.

## Métricas sugeridas

Ativação: 5+ peças em 7 dias. Valor: looks salvos ou "vou usar" por semana; % de looks com feedback positivo. Confiança: taxa de correção de sugestões de IA; uso de exportar/excluir (deve funcionar, não ser alto). Sem dados de disposição a pagar no Brasil na pesquisa — validar antes de definir preço.
