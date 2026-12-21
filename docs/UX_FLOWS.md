# Fluxos de UX

Navegação: 5 abas (**Hoje, Guarda-roupa, Stylist, Descobrir, Perfil**) + telas empilhadas (peça, cores, tamanhos, medidas, estilo, privacidade). Rotas em `app/lib/router.dart`. Capturas da build web em `docs/screenshots/`.

## 1. Entrada

`/bem-vindo` (proposta de valor em 4 pontos) → **Começar** → `/bem-vindo/criar-conta` (nome opcional, e-mail, senha com regra visível, aceite único de termos/privacidade com nota de que fotos, medidas e IA terão consentimentos próprios) → `/onboarding`.
Sessão existente pula direto para `/hoje`; sem onboarding concluído, o redirecionamento leva a `/onboarding`.

## 2. Onboarding (6 etapas, todas puláveis)

Objetivos → Rotina (ocasiões + texto livre) → Estilo (gosto / prefiro evitar, mutuamente exclusivos) → Caimento e conforto → Cores (amo / evito) → Clima (cidade; atalho para medidas opcionais) → **Tudo pronto**: "Com cerca de 5 peças… já consigo montar o primeiro look" → Adicionar primeira peça (abre o formulário sobre a aba Guarda-roupa) ou Explorar.
"Pular por agora" salva o que já foi preenchido e marca o onboarding como concluído. `/estilo` reabre o mesmo fluxo para edição.

## 3. Adicionar peça

Escolha **com foto** ou **sem foto**.
Com foto: consentimento (texto do que acontece com a imagem, opção "Cadastrar sem foto") → câmera/galeria → "Analisando cores…" → cores e estampa preenchidas com selo **sugestão** + aviso "confira antes de salvar" + avisos da análise (ex.: fundo complexo) → tipo, nome (obrigatórios), caimento, formalidade, aquecimento, estações, estilo, detalhes → Salvar.
Erros: imagem inválida/grande → mensagem da API; permissão de câmera negada → texto orientando as configurações.

## 4. Hoje

Saudação + data → faixa de clima (ou aviso "não configurado / indisponível / escolha sua cidade", que leva a `/estilo`) → ocasião (chips) → **Montar looks** → carrossel de até 3 looks ("1 de 3"), "Ficaram de fora: 2 por para lavar ou lavando".
Cada look: colagem (peça principal grande), ocasião, nomes, por que funciona, condições, peças faltando, trocas possíveis, "Todas as peças são do seu guarda-roupa", ações.
Estados: guarda-roupa com < 3 peças → estado vazio com "Adicionar peça"; sem combinação → mensagem da API com caminhos (adicionar peça, ver guarda-roupa).
Explicação da IA: pede consentimento na primeira vez, explicando que só nomes, cores, ocasião e clima são enviados.

## 5. Stylist

Vazio: proposta + 4 perguntas prontas + aviso de que o texto é redigido por modelo ou por regras. Conversa: bolhas, indicador "respondendo", looks interativos dentro da conversa, linha de transparência "Baseado em: 16 peças · clima · seu perfil de estilo — texto por IA". Erros aparecem como bolha de erro, sem perder a conversa. "Nova conversa" no topo. Entrada a partir de uma peça: "Como usar" abre o chat com a pergunta preenchida.

## 6. Descobrir

Atalhos para Coloração e Tamanhos → Raio-x (peças, combinações aproximadas) → paradas há mais de 60 dias → lacunas por tipo de peça (com o aviso "não são anúncios") → looks salvos.

## 7. Coloração

Introdução (o que é, que é preliminar, dicas de captura) → consentimento → selfie (câmera frontal ou galeria) → tocar Pele (2–3 pontos), Cabelo, Olhos, Papel branco; amostras aparecem como bolinhas com opção de limpar → checklist de condições → **Ver minha paleta** → resultado: rótulo, confiança, aproximação de estação, avisos, neutros/destaques/evitar perto do rosto, limitações, "Não parece com você?" (6 direções), refazer, apagar.

## 8. Tamanhos

Resumo das medidas (atalho para `/medidas`) → marca (somente com tabela verificada; sem tabelas, explica por quê) → tabela/linha (base corpo ou peça, data, selo DEMONSTRAÇÃO quando for o caso) → caimento → produto (opcional) → resultado: tamanho grande, alternativa, confiança, comparação por medida, motivos, ressalvas e fonte.

## 9. Perfil e privacidade

Perfil: nome, e-mail, cidade, cartão "Seu estilo", Nome e cidade, Medidas, Coloração, Privacidade, Licenças, Sair.
Privacidade: interruptores por finalidade (termos e política travados com "Necessário para usar o app"), compromissos, exportar (visualizar/copiar JSON), excluir conta (digitar EXCLUIR).
