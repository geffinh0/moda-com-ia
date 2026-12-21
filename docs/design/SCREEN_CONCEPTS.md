# Conceitos de tela (implementados)

Direção A + C. Rotas, API, autenticação e regras de negócio não mudaram; só a camada visual. Capturas em `docs/screenshots/4*.png`.

| Tela | Metáfora | O que mudou |
|---|---|---|
| Boas-vindas | A promessa escrita na mesa | Título sobre nogueira; quatro compromissos como lista editorial com fios, sem ícones em caixas. |
| Hoje | Mesa de corte | Data e clima em frases (com crédito CC BY da fonte), ocasiões como palavras, mesa vazia com o numeral do dia antes do primeiro look; depois, um look por vez sobre a mesa com o numeral atrás das peças. Troca por arrastar a mesa ou Anterior/Próximo, com deslize e esmaecimento (desligados em "reduzir movimento"). |
| Guarda-roupa | Arara e prateleira | Uma seção por categoria. Roupas em cabides de madeira numa barra que rola de lado; calçados, bolsas e acessórios numa prateleira. Busca, categorias e filtros como palavras. |
| Peça | Ficha de arquivo | A peça sozinha sobre a mesa, categoria em itálico, lavanderia como palavras, ficha técnica abaixo. |
| Stylist | Entrevista de revista | Pautas sugeridas como sumário; a pergunta vira citação com fio de latão; a resposta é uma coluna de texto; os looks aparecem na mesa. Sem balões de chat. |
| Descobrir | Edição sobre o seu guarda-roupa | Número de combinações como capa; Coloração e Tamanhos como matérias com amostras de tecido e fita métrica desenhadas; peças paradas e lacunas como colunas; looks salvos em mesas pequenas. |
| Perfil | Etiqueta de roupa | Estilo escrito numa etiqueta de tecido Bone com borda costurada; contas e privacidade como linhas simples. |
| Navegação | Aba costurada | Sem a pílula do Material: o item atual ganha uma costura de latão na borda superior. |

## Ainda com o visual do tema, sem metáfora própria

Onboarding, formulário de peça, Coloração, Tamanhos, Medidas e Privacidade herdaram cores, fontes e controles do tema escuro, mas mantêm a estrutura de formulário. Formulários são infraestrutura; a próxima rodada pode dar a Tamanhos a fita métrica e à Coloração as amostras de tecido em tela cheia.

## Limites honestos

- Com `BACKGROUND_PROVIDER=none` (padrão), fotos de usuários aparecem como fichas, não como recortes. Recorte real exige `BACKGROUND_PROVIDER=rembg` no backend.
- O app ainda não foi medido em aparelho Android (não há SDK Android neste ambiente). A mesa usa só imagens, sombras e um `CustomPainter` leve; nenhum shader foi levado do Lab para o app.
