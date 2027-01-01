# Changelog — Pauta (app)

As versões do aplicativo, Android e Web. Cada versão é uma tag `vX.Y.Z`
neste repositório e um Release no GitHub com o APK; a versão Web vai ao ar
com o push em `master`. A mais recente vem primeiro.

As mudanças de servidor que acompanham cada versão estão no `CHANGELOG.md`
do `pauta-api`.

## 1.3.0 — 01/01/2027

### Melhorias
- **Músicas da escala separadas por momento**: cada momento é um título com as
  músicas dele. Ao editar, arraste a música para mudar a ordem ou passá-la
  para outro momento, e use as setas para mover o momento inteiro.
- A folha de Elogiar mostra as pessoas com o rosto, em colunas, e as frases
  prontas embaixo da mensagem.

### Correções
- Com a letra do celular maior, a hora não quebra mais em Cultos da igreja, e
  o nome da música aparece em até três linhas na escala.

## 1.2.0 — 31/12/2026

### Novidades
- **App do iPhone**, em teste antes de chegar à App Store: avisos, entrada com
  Face ID e o metrônomo tocando com a chave de silencioso ligada.

### Correções
- Quem saía da conta e entrava de novo sem fechar o app ficava sem receber
  avisos até a próxima abertura.

## 1.1.0 — 26/12/2026

### Novidades
- **Notificações no Início**: o sino guarda o que foi avisado nos últimos 30
  dias. Em Perfil › Escolher avisos, você desliga os tipos que não quer.
  Escala publicada, mudada ou cancelada sempre avisa.
- **Confirmo no próprio aviso**: no Android e no Chrome, o aviso da escala e
  o lembrete trazem o botão Confirmo, e a presença é gravada sem abrir o app.
  No iPhone, tocar no aviso abre a escala.
- **Ordem do culto**: em Músicas da escala, "Oração, avisos…" põe entre as
  músicas o que mais acontece no culto, como a pregação. É opcional e sai
  também no texto compartilhado.
- A Agenda mostra o rosto de quem serve em cada escala, e o repertório mostra
  a capa das músicas que têm vídeo no YouTube.

### Melhorias
- No Início, o cartão da próxima escala ficou menor e sobra mais espaço para
  os atalhos.

### Correções
- Com a letra do celular aumentada, o dia não é mais cortado na Agenda.
- O "+ recado" das músicas da escala não quebra mais no meio da linha.

## 1.0.0 — 25/12/2026

A versão que vai para a Google Play. As funções são as mesmas da 0.72.0.

### Correções
- A página de exclusão de conta mostra o endereço atual do Pauta no
  navegador, `app.pautalouvor.com.br`.

## 0.72.0 — 22/12/2026

### Melhorias
- O visual ficou mais leve em todas as telas: títulos de bloco em negrito,
  avisos mais claros e cartões brancos no lugar dos blocos azuis e bege.
- No Início, o selo lima aparece só no que pede uma resposta sua.
- Em Montar o mês, as funções sem ninguém aparecem num aviso só, com uma
  linha por dia.
- Na cifra, os acordes não abrem mais espaços entre as palavras, e "Refrão"
  e as outras partes da música aparecem em negrito, sem colchetes.

### Correções
- Com a fonte do celular aumentada, o calendário não corta mais o sábado e
  os nomes dos atalhos e botões não quebram no meio da palavra.

## 0.71.0 — 20/12/2026

### Correções
- O tom que você muda na cifra com − e + agora fica guardado no aparelho
  para cada música. Se você abaixou o tom na passagem, a cifra abre nesse
  tom no culto. Se quem lidera mudar o tom da escala, vale o tom novo.

## 0.70.0 — 17/12/2026

### Novidades
- **Click do culto**: a partir da escala, as músicas do culto em ordem, cada
  uma com o metrônomo no BPM dela. No tablet deitado e no computador, a letra
  fica ao lado e rola sozinha.
- Na letra e na cifra, o gesto de pinça aumenta e diminui o texto.
- Arrastar a letra para o lado passa para a próxima música ou volta para a
  anterior, na escala e no Click do culto.

### Melhorias
- O leitor de letra e cifra ganhou uma barra flutuante com Tom, Rolagem,
  Click e Opções. Ela some enquanto você lê e volta quando você chega ao
  topo ou ao fim. O Tom vai direto a qualquer um dos doze tons e tem o
  capotraste; a Rolagem tem a velocidade num controle deslizante. Música
  anterior e próxima viraram setas no alto da tela.
- A cifra ficou mais espaçada: mais distância entre as linhas e das bordas
  da tela.
- No Início, em celulares mais estreitos, Cultos, Ensaio e Ministrante viram
  uma tabela, com o nome à esquerda e o valor à direita, e os cultos lado a
  lado. O título do cartão cabe numa linha: "EM 3 DIAS · MINHA ESCALA".
- O "Modo culto" sempre abre na primeira música.

### Removido
- "Marcar como tocada": na escala, o número da música voltou a ser só a
  posição dela.

## 0.69.4 — 16/12/2026

### Correções
- No cartão da próxima escala, em celulares mais estreitos, o Ensaio se
  alinha pela margem direita e o Ministrante, quando desce para a linha de
  baixo, fica à esquerda com o nome embaixo do rótulo.

## 0.69.3 — 16/12/2026

### Correções
- Na escala, as suas funções ficam ao lado de "Funções" quando cabem; só o
  que não cabe desce para a linha de baixo, alinhado à direita.

## 0.69.2 — 16/12/2026

### Melhorias
- Letras maiores no app inteiro: textos, rótulos e títulos ficaram mais
  fáceis de ler.
- No Início, o cartão da próxima escala mostra o sol ou a lua no lugar de
  "Manhã" e "Noite", e Culto, Ensaio e Ministrante ocupam a linha de ponta a
  ponta.
- Na escala, quando você tem mais de uma função, os selos ficam lado a lado
  embaixo de "Funções".

### Correções
- O "Agora não" do aviso para receber avisos no navegador voltou a parecer
  botão e ficou alinhado ao "Ativar avisos".
- Com letras grandes no celular, a folha "Tudo no Pauta", as telas vazias e o
  tom da música não cortam mais o texto.

## 0.69.1 — 16/12/2026

### Melhorias
- Na equipe escalada, quem ministra aparece com o selo "Ministrante" ao lado
  do nome, em vez de uma linha separada no topo.

### Correções
- As linhas do cartão da escala vão de uma borda à outra.
- O botão "Ver mais"/"Ver menos" da equipe escalada não fica mais colado na
  linha de cima.

## 0.69.0 — 15/12/2026

### Novidades
- Integrantes em ordem alfabética, cada pessoa uma vez, com o filtro "Mais de
  uma função" para ver quem toca mais de um instrumento.
- Na sugestão de música, "Letra" e "Cifra" abrem a letra guardada no Pauta;
  o link de fora só abre quando a música não tem letra no app.

### Melhorias
- A escala num cartão só: a data com o "Confirmado" embaixo, sol e lua no
  lugar de Manhã e Noite, o ensaio com o dia por extenso ("sábado 16:00") e
  as suas funções em selos.
- As músicas da escala sem contagem, com o título mais destacado; Músicas da
  escala num cartão só, com "Adicionar" e os botões com espaço entre eles.
- Avaliar escala em cartões, com a foto e as funções de cada pessoa que
  serviu.
- Convites, Cultos da igreja e Avaliar escalas no novo layout, com menos
  texto.
- O relevo dos botões ficou mais leve.
- O painel da música na escala não mostra mais a letra: ela abre pelo botão.

### Correções
- "Compartilhar" no computador: onde o navegador não tem compartilhamento
  (Chrome no Linux, Firefox), o texto vai para a área de transferência, em
  vez de não acontecer nada.
- Botões e opções que encostavam uns nos outros (link público, cifra e
  outras linhas que quebram).
- Saiu "Aceitar sem pôr no culto" da sugestão para uma data com escala, e
  saiu "Copiar letras" das músicas da escala.

## 0.68.0 — 15/12/2026

### Novidades
- Elogios: depois do culto, quem serviu na escala elogia quem serviu junto,
  com uma frase pronta ou escrita, e a equipe toda vê na escala. Os que você
  recebeu ficam em Início › Elogios, e quem recebe ganha um aviso.
- Dar parabéns: na folha de Aniversários, a linha de quem faz aniversário
  hoje ganha o botão.
- Quem ministra monta as músicas da escala publicada: escolhe, tira e
  ordena, muda tom, momento e recado e usa "Usar … para todos" no leitor.
- Minha anotação nesta escala: em cada música da escala, um texto só seu
  para aquele culto, que aparece no leitor e abre sem internet.

### Melhorias
- Cada bloco num cartão branco sobre o fundo: o título da música e a data
  da escala em cartão, e o repertório num cartão por letra.
- Os títulos dos blocos ficaram mais escuros, as bordas um pouco mais
  marcadas, e os botões ganharam uma sombra curta de relevo.
- Na música, o artista sem letras maiúsculas e "Anotar algo para você" numa
  linha só.

## 0.67.0 — 14/12/2026

### Novidades
- Editar música em quatro abas: Música, Tom, Cifra e Links. Um erro ao
  salvar leva direto à aba do campo.
- No cartão da sua próxima escala, no Início, aparece quem ministra ("Você",
  quando é você) no lugar da contagem de músicas.

### Melhorias
- Os campos de texto ficaram brancos, como os botões, em todo o app.
- Em Editar música, "Adicionar referência" do hinário só aparece para hino, e
  BPM e Duração ficam lado a lado.
- No leitor de cifra e letra, o click, a velocidade e o rolar viraram um botão
  só, separado por fios, da mesma altura do "Próxima".
- Na escala, quem serve em duas funções vê os dois ícones em "Sua função"; o
  recado de cada pessoa ("Responsável") vem ao lado do nome; e as músicas
  ganharam folga, com o tom longe da borda.
- O aviso de presença ficou só com a pergunta e os botões.

## 0.66.0 — 14/12/2026

### Melhorias
- Entrar e Cadastrar de cara nova: o logotipo no centro, o nome de cada campo
  em cima dele, o botão "Entrar" em azul e "Cadastre-se" logo abaixo. No tema
  escuro, a tela ficou mais leve.
- Em todos os formulários, o nome do campo fica em cima, sempre visível, com
  um exemplo dentro.
- Botões e opções redesenhados: o que se pode tocar aparece em branco, em
  relevo sobre o fundo, e o que está escolhido fica azul, com o visto em lima.
  Dá para ver na hora o que já está escolhido. "Editar", "Ver mais" e
  "Adicionar culto" viraram links.
- O botão principal e o botão flutuante saem no azul da marca também no tema
  escuro.
- Saiu o cinza: etiquetas, selos, nomes na escalação e o interruptor
  desligado usam o azul da marca.
- Cifra, Letra, YouTube e Spotify sem link aparecem vazados, para não
  parecerem disponíveis.

## 0.65.2 — 13/12/2026

### Melhorias
- Os botões secundários (Editar, Modo culto, Copiar letras, Próxima, Marcar
  como tocada e os outros) ganharam uma caixa azul suave, e não somem mais na
  cor do fundo da tela. Os de remover e apagar ficam em vermelho-claro.
- No leitor de cifra e letra, o ⋮ do alto junta Metrônomo, Versão da cifra,
  Aparência da leitura e Abrir no site. O botão "Cifra: Original" saiu de
  cima da cifra, e a barra de cima ficou só com o tom.

### Correções
- Na cifra, acordes juntos não partem mais a palavra ("me d eres" volta a
  ser "me deres"): o espaço que eles pedem fica entre uma palavra e outra.

## 0.65.1 — 09/12/2026

### Correções
- Na escala, os ícones de data, ensaio, função e tom aparecem na cor da
  marca, e não mais num quadrado da cor do fundo. O que é seu (sua função, o
  tom desta escala) fica na lima. O mesmo vale para o histórico da escala.
- No Início, "Manhã 08:30 · Noite 19:00" aparece inteiro: o horário da noite
  era cortado, com espaço sobrando ao lado do ensaio e das músicas.

## 0.65.0 — 09/12/2026

### Novidades
- Na Agenda, "Publicar os rascunhos de dezembro" publica o mês de uma vez. O
  que ainda não tem ninguém escalado continua rascunho, e o aviso diz quais.
- "Copiar letras" na escala: as letras do culto, na ordem, para a projeção.
- No leitor, um pedal Bluetooth ou o teclado viram a página, e o capotraste
  fica guardado por pessoa e por música ("Capo 4 · soa B").
- Minha anotação: uma nota na música que só você vê.
- Ao escolher o tom de uma música da escala, o tom em que quem ministra
  cantou da última vez, com "Usar".
- "Pode todos os dias de janeiro?" em Minha disponibilidade, e quem lidera vê
  quem já respondeu em Quem não pode.
- "Repetir toda quarta" no seletor de datas.
- Escalas no calendário (Perfil › Ferramentas): um link que o Google Agenda e
  o iPhone assinam, e que se atualiza sozinho.

### Melhorias
- O Início tem uma entrada só para criar escala, em vez de três.
- Convites mostra o avatar de cada pessoa.
- Ministrante usa o mesmo sinal das funções: lápis quando há alguém, "+"
  quando falta.
- Minha disponibilidade sem dia marcado diz "Disponível em todos os dias".
- O dia do ensaio, a data da sugestão e a do evento da equipe abrem a grade
  mensal do app.
- No arquivo de músicas, o filtro de temas fica na barra.

## 0.64.0 — 08/12/2026

### Novidades
- "Avaliar escalas" virou atalho de quem lidera no Início: o número conta as
  escalas das últimas duas semanas sem avaliação, e a tela mostra as que
  faltam, mês a mês.
- A tela de escalar avisa, antes de salvar, a regra da escala que a escolha
  quebra: duas pessoas que nunca ficam juntas, quem vai junto sem o par e o
  limite do mês. Escalar à mão continua livre.

### Melhorias
- Liderança no Início em quatro atalhos do mesmo tamanho: Avisos, Rascunhos,
  Sugestões e Avaliar escalas. O lembrete de avaliar saiu dos Avisos.
- "Tudo no Pauta" ganhou Avaliar escalas.

## 0.63.0 — 08/12/2026

### Novidades
- Quem lidera é lembrado de avaliar a escala depois do culto: no alto da
  escala e nos Avisos do Início, por até 14 dias.
- O metrônomo foi redesenhado, com a figura rítmica de cada compasso, e abre
  pela linha Andamento da música.
- No Repertório, as letras de A a Z separam a lista.

### Melhorias
- A página da música começa pela cifra, a letra e as gravações; tom,
  andamento e duração ficam embaixo, em Detalhes, e os temas viram etiquetas.
- Editar música ficou numa página só, com menos texto, e a duração se escolhe
  em minutos e segundos.
- O menu ⋮ mostra um ícone em cada ação. "Duplicar escala" saiu do menu.
- Os botões de texto ganharam caixa: o toque vale no botão inteiro, não só na
  palavra.
- A escala ficou sem a linha de tons, e o ensaio é da escala: quem confirmou a
  escala não responde o ensaio à parte.
- Relatórios do repertório e Participação com menos texto; Quem não pode no
  desenho da Agenda, com o motivo de cada um; Integrantes com busca e
  agrupados por função.
- Equipe e Perfil só com o menu, e as datas sem escala da Agenda numa folha.
- "Servindo em harmonia" na abertura do app.

## 0.62.0 — 08/12/2026

### Novidades
- O cadastro pede a sua autorização para os dados sensíveis numa caixa
  própria: estar numa equipe de louvor revela a sua fé, e o motivo de uma
  ausência pode falar da sua saúde.

### Melhorias
- Os ícones crescem junto com o tamanho de fonte do celular, como o texto.
- A Agenda busca só os eventos da equipe do mês que você está vendo, e não a
  lista inteira dos que já passaram.

### Correções
- Depois de trocar a senha, outro aparelho que estava com a senha antiga sai
  na hora.

## 0.61.0 — 08/12/2026

### Novidades
- Na Agenda, os dias e as escalas em que você está aparecem em lima, sem
  precisar trocar para "Minhas escalas": o mês da equipe e o seu ficam na
  mesma tela.
- O atalho "Minhas escalas" da Início abre a lista das suas próximas escalas.

### Melhorias
- Quem faz mais de uma coisa na escala vê o ícone de cada função ao lado de
  "VOCÊ" (por exemplo, microfone e baixo).
- O bloco da data mostra também o mês (DOM 13 DEZ), e a linha da escala diz o
  horário ou o nome da escala no lugar de "Domingo, dezembro".
- Letras maiores nos textos pequenos do app inteiro, para ler melhor.
- Com a fonte do celular grande, o "VOCÊ" quebra em duas linhas em vez de
  cortar a função, e o tour deixa os botões sempre à vista.

## 0.60.0 — 07/12/2026

### Novidades
- Início em atalhos: abaixo da próxima escala, "Minha participação" (Minhas
  escalas, Minha disponibilidade, Músicas novas) e, para quem lidera,
  "Liderança" (Avisos, Rascunhos, Sugestões).
- "Tudo no Pauta": uma folha com busca que leva a qualquer parte do app.
- Músicas novas de todas as suas equipes, separando "Nova" de "Em
  aprendizado".
- Minha disponibilidade diz como está o mês que vem: se falta avisar, os dias
  já avisados ou que a escala já saiu.

### Melhorias
- Nova cara: texto em Nunito e ícones mais leves e arredondados, botões sem
  formato de pílula e o cartão da próxima escala redesenhado.
- No calendário de disponibilidade, os dias com escala publicada ficam
  apagados para quem não lidera: para eles, fale com quem lidera.

## 0.59.0 — 06/12/2026

### Novidades
- Metrônomo completo, como no app de metrônomo: no ícone de ajustes da letra
  e da cifra, o BPM muda ao vivo (segure − ou + para pular de 5), cada tempo
  vira normal, acento ou mudo, e dá para escolher subdivisão (colcheias,
  tercinas, semicolcheias), contagem de entrada, timbre (Madeira, Digital,
  Cowbell, Clave), volumes e, no Android, a saída de áudio. Cada um escolhe no
  seu aparelho, e ele lembra por música.
- Quem lidera grava na música o BPM acertado no ensaio, direto do metrônomo.
- Metrônomo livre, para estudar sem música, em Perfil › Metrônomo, com
  compasso, Bater o tempo, Pausar e Parar.
- Compassos 5/4 e 7/8 na música.

### Melhorias
- No Android, o click para quando o Pauta vai para segundo plano, como no
  navegador.

## 0.58.0 — 06/12/2026

### Novidades
- O click do metrônomo também toca no navegador e no iPhone (com o Pauta na
  tela de início): o mesmo botão e o mesmo som da letra e da cifra no
  Android. Para quando a aba fica escondida ou a tela bloqueia.

## 0.57.0 — 06/12/2026

### Novidades
- Regras da escala, em Equipe › Escalas: duas pessoas que nunca ficam na
  mesma escala, duas que vão juntas e o máximo de escalas no mês de alguém.
  O copiloto e os Sugeridos seguem as regras; escalar à mão continua livre,
  com um aviso na vaga.
- "Montar o mês de uma vez" na Agenda, embaixo das datas sem escala: um
  toque abre a proposta do copiloto para as datas em aberto do mês, como
  rascunho, para você revisar.
- O Copiloto de Escalas aparece para quem lidera qualquer equipe, sem
  precisar ser liberado.
- Click do metrônomo na letra e na cifra (Android): a música com BPM ganha
  um botão embaixo que toca o click no andamento da equipe, mostrando o
  número de cada tempo. Para ao trocar de música, ao sair da tela, numa
  ligação ou ao tirar o fone.
- BPM e compasso na música, em Editar música, com "Bater o tempo" para
  achar o número no toque. O BPM da gravação aparece de dica.

### Melhorias
- Os Sugeridos de cada função contam quem você já escolheu nas outras,
  mesmo antes de salvar.
- A tela da música mostra o andamento da equipe: "Calma · 72 bpm · 6/8".

## 0.56.0 — 05/12/2026

### Melhorias
- Quem ainda não pôs foto ganha um desenho com a marca do Pauta no lugar da
  inicial. Cada pessoa tem sempre o mesmo desenho, em qualquer tela e
  aparelho.

## 0.55.2 — 04/12/2026

### Correções
- No Android, os avisos aparecem com a nota do Pauta na barra de status, em
  vez de um quadrado branco, tanto no app quanto no Pauta aberto pelo
  navegador.

## 0.55.1 — 04/12/2026

### Melhorias
- A abertura do app ficou mais simples: a nota vai direto do centro da tela
  ao nome, sem girar, e o app abre mais rápido na primeira vez.

## 0.55.0 — 04/12/2026

### Novidades
- Logo nova: "pauta" com uma mínima no lugar do p, e cores novas, cobalto
  com destaque em verde-limão. O ícone do aparelho e o do navegador mudam
  junto.
- Ao abrir o app, a nota sai do centro da tela e vai para o nome.

## 0.54.0 — 04/12/2026

### Melhorias
- Na escala, o "Não posso" virou "Surgiu um imprevisto", num botão discreto
  embaixo do "Confirmo": a escala já é montada com os dias em que cada um
  avisou que não pode, então confirmar é a resposta esperada. O imprevisto
  continua avisando a liderança e abrindo a vaga para alguém cobrir.
- Pelo WhatsApp, o pedido de confirmação chega na segunda da semana do
  culto, só com "Confirmo". A tela de Avisos pelo WhatsApp e a Ajuda
  explicam o novo horário.

## 0.53.2 — 04/12/2026

### Correções
- A cifra muda de verdade ao trocar entre tom maior e menor: uma cifra em A
  aberta em Am agora aparece com os acordes de lá menor (Am, C, G), e não
  mais com os de lá maior.

## 0.53.1 — 03/12/2026

### Melhorias
- Na escala, depois de confirmar presença ou o ensaio, a resposta vira um
  selo discreto (**Confirmado**, **Você vai**) no quadro do topo, no lugar
  dos dois quadros verdes. Toque no selo para mudar a resposta.

## 0.53.0 — 03/12/2026

### Novidades
- **Sem internet de ponta a ponta.** No navegador e no iPhone com o Pauta
  na tela de início, o app abre mesmo sem conexão, com as escalas já
  guardadas.
- **Responder sem rede.** "Confirmo" e "Não posso" sem internet ficam
  guardados e são enviados quando a conexão voltar; a escala mostra que a
  resposta está esperando, com "Desfazer".
- **Escala guardada no aparelho.** Na escala, o selo diz se as músicas estão
  disponíveis sem internet, com **Guardar agora** quando falta alguma.

### Correções
- Abrir o app sem internet não leva mais à tela de entrar: ele abre com a
  sua conta e as escalas guardadas.

## 0.52.0 — 02/12/2026

### Novidades
- **Avisos pelo WhatsApp.** Em Perfil › Avisos pelo WhatsApp, toque em
  Ativar e envie a mensagem que abre na conversa com o Pauta. Você recebe o
  aviso quando uma escala sua é publicada, um lembrete se ainda não
  respondeu e outro na véspera, e responde **Confirmo** ou **Não posso** ali
  mesmo. Para parar, desligue no Perfil ou responda SAIR.

### Correções
- Em Avaliar escala, a nota de cada pessoa quebra a linha em vez de cortar.

### Removido
- O envio da escala ao grupo do WhatsApp pelo número do Pauta. O botão de
  compartilhar continua.

## 0.51.0 — 30/11/2026

### Novidades
- **Avaliar escala.** Depois do culto, quem lidera dá de 1 a 5 em perguntas
  como "O louvor fluiu?", escreve o que deu certo e o que melhorar e, se
  quiser, avalia cada pessoa que serviu. Só a liderança daquele momento lê;
  quem entrar na liderança depois não vê, e a equipe nunca vê.
- **Avaliações na ficha do integrante**, com a média e as notas.

### Melhorias
- Os Sugeridos e o Copiloto de Escalas passam a considerar as avaliações,
  com peso leve.

## 0.50.0 — 28/11/2026

### Novidades
- **Claude e ChatGPT pela sua conta.** O Claude no navegador e no celular e o
  ChatGPT conectam ao Pauta pelo endereço do servidor e o seu login, sem
  chave. As conexões aparecem em Perfil › Segurança › Assistentes de IA, com
  **Desconectar**.
- **Assistentes de IA por equipe.** Quem lidera liga ou desliga em Equipe ›
  Dados da equipe.
- **Sugeridos na escalação.** Ao abrir uma função, o Pauta sugere até três
  pessoas, com o motivo ("Há 5 semanas sem servir").
- **Culto sem internet em qualquer escala.** As suas escalas dos próximos 30
  dias (para quem lidera, as da equipe até o fim do mês seguinte) ficam no
  aparelho com letra e cifra, sem precisar abrir. O Perfil mostra quantas.

### Melhorias
- A Agenda carrega mais rápido: no máximo duas consultas por tela.

## 0.49.0 — 23/11/2026

### Novidades
- **Respostas à vista.** A linha de cada escala na Agenda diz quantos
  confirmaram, e fica em vermelho quando alguém respondeu que não pode. Quem
  lidera recebe na Home o aviso da recusa, que abre a escala.
- **Presença na Participação.** O relatório mostra, por pessoa, quantas
  escalas ela recusou e em quantas não respondeu.

### Melhorias
- No cadastro pela busca, a música já vem com a duração do vídeo.

## 0.48.0 — 23/11/2026

### Novidades
- **Confirmar presença.** Quem está numa escala publicada responde
  **Confirmo** ou **Não posso** na própria escala. A Home avisa quem ainda
  não respondeu, e a equipe vê quem confirmou. O "não posso" chega a quem
  lidera, com **Substituir** na escala.
- **Posso cobrir.** Quando alguém responde que não pode, quem está fora
  daquela escala vê **Posso cobrir**. Quem lidera aprova com um toque, e a
  pessoa entra nas mesmas funções.
- **Link público.** Nos três pontinhos da escala publicada: um endereço que
  abre a escala no navegador de quem não usa o Pauta e serve para imprimir.
  Dá para esconder os nomes de quem serve e para desativar o link.
- **Modo culto.** Na lista de músicas, abre a cifra na primeira música que
  falta tocar. As escalas da semana vão para o aparelho com letra e cifra,
  mesmo sem terem sido abertas.
- **Ensaio.** Quem lidera escreve a **pauta do ensaio**, e quem está
  escalado responde **Vou** ou **Não vou**.
- **Duração das músicas.** A música ganha duração (digitada como 4:30), e a
  escala mostra quanto tempo o repertório leva.

## 0.47.0 — 22/11/2026

### Novidades
- **Versões da cifra.** Na cifra, **Cifra: Original** abre as versões da
  música. Quem lidera cria uma versão a partir da que está aberta
  ("Correção", "Arranjo do ensaio"), sem mexer na original, e pode editar ou
  apagar depois. As linhas que a versão mudou aparecem com uma barra ao lado.
- **A versão da escala.** Aberta pela escala, a versão escolhida por quem
  lidera ganha **Usar para todos**: a equipe passa a abrir a cifra daquela
  escala nela, e quem já está com a cifra aberta vê a troca em instantes.
  Cada pessoa ainda pode trocar de versão só para si.

## 0.46.1 — 22/11/2026

### Melhorias
- No fim da letra e da cifra de uma música da escala há o botão **Marcar
  como tocada**, o mesmo do número na lista da escala.

## 0.46.0 — 22/11/2026

### Novidades
- **Acordes em graus.** Na aparência da leitura (a paleta no topo da cifra),
  "Acordes em graus" mostra I, IV, VIm no lugar das notas, pelo tom que está
  na tela.
- **Marcar como tocada.** Na escala, tocar no número da música risca a que já
  foi e destaca a próxima; tocar de novo desfaz. Vale só no seu aparelho.
- **Tons do culto.** Embaixo das músicas de cada culto aparece a sequência de
  tons, com aviso quando há um salto de tom entre uma música e a seguinte.

### Correções
- Verso com o acorde só no fim ("Em santidade servirei  F#m") saía numa linha
  só, em cinza; o acorde volta para cima do verso.

## 0.45.2 — 21/11/2026

### Correções
- Cifras que apareciam sem os acordes coloridos, com os acordes numa linha
  à parte, agora saem certas: as coladas de outro app com caracteres
  invisíveis, as com acorde diminuto escrito "Aº" e as com "(intro)".
- "Do app" na aparência da leitura mantém o fundo de sempre do app; só a cor
  dos acordes muda.

## 0.45.1 — 21/11/2026

### Correções
- A cifra não mostra mais os traços da sílaba esticada ("me---do",
  "co---ro"), inclusive nas cifras já guardadas.

## 0.45.0 — 21/11/2026

### Novidades
- "Aparência da leitura" na letra e na cifra: tamanho da letra, fundo
  (escuro, claro, papel ou preto) e a cor dos acordes, guardados no
  aparelho.

### Melhorias
- A cifra ocupa quase a tela inteira: uma barra só no topo, o título numa
  linha e anterior, próxima e a rolagem numa faixa fina embaixo, sem botões
  por cima da letra.
- Acordes em laranja e em negrito, com mais contraste sobre o fundo e a
  letra.

## 0.44.0 — 20/11/2026

### Novidades
- Cifra no Pauta: quem lidera cola a cifra em Editar música › Dados da
  música — com os acordes em cima da letra, em ChordPro ou o `.txt` baixado
  do Cifra Club — e a equipe lê no app, já no tom da escala.
- − e + mudam o tom só para você. Quem lidera usa "Usar F para todos" no
  ensaio, e a cifra muda sozinha na tela de quem está com ela aberta.
- Rolagem automática na letra e na cifra, com quatro velocidades.
- A cifra e a letra das músicas da escala abrem sem internet.

### Melhorias
- "Abrir no Cifra Club", "Colar cifra" e "Ver como fica" no cadastro da
  cifra.
- Cada cifra nova diz de onde veio, com a confirmação de que a equipe pode
  guardá-la.

## 0.43.0 — 29/10/2026

### Novidades
- "Denunciar" na música do repertório de outra equipe (ao adicionar música) e
  na foto de perfil de quem está na equipe.

### Melhorias
- O app passa a falar com `api.pautalouvor.com.br`, e as páginas legais e os
  guias abrem em `pautalouvor.com.br`.
- Política de privacidade e termos com o responsável e o e-mail de contato
  (`contato@pautalouvor.com.br`).
- A Ajuda e a tela da chave do assistente de IA dizem que ele também cadastra
  músicas e marca quem não pode.

## 0.42.0 — 15/10/2026

### Novidades
- Esqueci minha senha: informe o seu e-mail, receba um código e crie uma
  senha nova sozinho. Ao salvar, você já entra no app.

### Melhorias
- Sem acesso ao e-mail, o recado para pedir a senha a quem lidera continua
  na mesma tela.

### Correções
- Texto da escala: "(ministrante)" aparece uma vez só, na primeira função de
  quem ministra.

## 0.41.0 — 15/10/2026

### Novidades
- Grupo do WhatsApp: "Responder quando marcarem o Pauta". Ligado, quem está
  no grupo escreve @Pauta e recebe a próxima escala, as músicas, o ensaio ou
  a agenda do mês.

## 0.40.0 — 14/10/2026

### Novidades
- Sugerir com IA: escolha quantos hinos entram na sugestão — tanto faz,
  nenhum, 1, 2 ou 3.
- Peça até 15 músicas e fique com as que servem: cada sugestão tem Fixar,
  Trocar e Tirar, e o que você tirou dá para trazer de volta.

### Melhorias
- Um campo só para o tema e a ideia central da mensagem.
- A quantidade de músicas começa no que o culto costuma ter.
- O cadeado virou "Fixar", escrito, com a explicação na tela: a música
  fixada fica quando você pede um ajuste.

## 0.39.0 — 14/10/2026

### Novidades
- Tour para quem lidera: na primeira abertura, quem é dono ou líder vê onde
  monta a equipe — cultos, integrantes, convites, repertório e a escala —, e
  no fim abre o guia do líder.
- Guias no site: o passo a passo do líder e o do integrante, com as telas do
  app, abertos pela Ajuda.

### Correções
- O tour não trava mais ao passar rápido por telas em que o ponto destacado
  ainda está carregando.

## 0.38.0 — 14/10/2026

### Novidades
- Momentos do culto da sua igreja: em Equipe › Escalas › Momentos do culto,
  renomeie, reordene ou exclua os de sempre e cadastre os seus. Ao montar as
  músicas, "Novo momento" cadastra na hora; "Outro" continua para o que
  acontece uma vez só.
- Escala por dia ou por culto: em Cultos da igreja, escolha "Uma por culto"
  para cada culto ter a sua escala — equipe, músicas, ensaio e quem ministra.
  A nova escala vem com o próximo culto sem escala, e "Copiar de" repete a
  equipe de outro culto do dia.
- O Copiloto de Escalas monta o mês por culto, nas equipes que escalam assim.

### Melhorias
- Na escala de um culto só, o nome do culto aparece nas telas, no texto do
  WhatsApp e no calendário — sem repetir a hora quando o nome já a diz.
- A Home junta as suas escalas do mesmo dia: "Também neste dia: Noite 19:00".
- O arquivo do calendário leva a hora no nome.

### Correções
- Duplicar uma escala agora leva o momento de cada música.

## 0.37.0 — 14/10/2026

### Melhorias
- A aba Equipe virou um painel por assunto — Músicas, Pessoas, Escalas e
  Configurações —, e a engrenagem de "Gerenciar equipe" saiu: o que estava lá
  aparece direto na aba.
- Os integrantes têm tela própria, aberta pela linha "Integrantes", que mostra
  quantos são. A aba não precisa mais ser rolada até o fim da lista.

### Correções
- Trocar de equipe com a aba Equipe aberta mostrava ainda a equipe anterior.

## 0.36.0 — 14/10/2026

### Novidades
- Avisos neste navegador: na versão Web, a Home oferece "Ativar avisos", e a
  escala publicada, as trocas e os lembretes chegam mesmo com a aba fechada.
  No iPhone, adicionando o Pauta à tela de início.
- "Ouvir as músicas no YouTube": na escala, as músicas tocam em sequência,
  na ordem do culto.
- "Adicionar ao calendário": a escala e o ensaio vão para o Google Agenda ou
  para a agenda do celular.
- Para quem lidera, a Home avisa da escala desta semana que ainda está sem
  músicas, e uma equipe nova ganha os "Primeiros passos" até a primeira
  escala.

### Melhorias
- O cancelamento de um evento avisa a equipe, e a tela diz isso.
- A agenda mostra inteiros os meses mais antigos.

### Correções
- Sair da conta apaga a agenda guardada no aparelho: num computador
  compartilhado, quem entrava depois via a agenda de quem saiu.

## 0.35.1 — 07/10/2026

### Melhorias
- O pedido de digital aparece em português ("Confirme que é você",
  "Cancelar"), e o rosto reconhecido entra direto, sem o toque extra em
  "Confirmar".
- A marca do Pauta não se mexe mais na passagem da abertura para o pedido de
  digital.

### Correções
- Depois de várias digitais erradas, a tela de desbloqueio e o Perfil dizem
  "Muitas tentativas" em vez de não fazer nada.
- Quem tirou as digitais do celular depois de ligar a biometria deixava de
  conseguir abrir o app direto: agora, entrando com a senha, a biometria se
  desliga e as próximas aberturas vão direto ao app.
- A linha "Entrar com biometria" do Perfil volta a mostrar o efeito do toque.

## 0.35.0 — 07/10/2026

### Novidades
- Montar o mês com o copiloto (menu "Nova" da agenda): a escala de todos os
  dias do mês de uma vez, com o porquê de cada escolha, o equilíbrio de
  quem serve quantas vezes, trocas, travas e "salvar como rascunho". Só para
  quem lidera, nas equipes em que o recurso está ligado.
- Sugerir com IA, na montagem das músicas de cada culto: escreva o tema da
  mensagem e receba músicas do repertório da equipe, com o motivo de cada
  uma e o aviso de quando foi cantada há pouco.

## 0.34.0 — 01/10/2026

### Melhorias
- O topo da escala mostra cultos, ensaio e sua função um embaixo do outro,
  com o horário à direita. Nada mais quebra em duas linhas nem encolhe:
  "Vocal · Teclado" e "Culto da Terceira Idade" aparecem inteiros. O mesmo
  vale para tom, tipo e andamento na tela da música e para data e horário
  dos eventos da equipe.
- A tela Assistentes de IA e a Ajuda contam que o assistente de quem lidera
  também edita e publica escalas, sempre a pedido, com os mesmos avisos do
  app.

## 0.33.0 — 30/09/2026

### Melhorias
- Na escalação, "Convidar alguém de fora" virou "Adicionar alguém de fora da
  equipe", e o selo "Convidado" virou "Fora da equipe": vale para quem é de
  outro ministério da igreja, e não só para quem vem de outra igreja.
- A Ajuda explica que o assistente de IA cadastra, com a sua confirmação,
  quem não é da equipe ao montar a escala do mês.

### Correções
- O aviso "Escala publicada" com o botão "Compartilhar" ficava na tela até
  alguém tocar nele. Agora ele some sozinho depois de alguns segundos e tem
  um X para fechar — o mesmo vale para "Desfazer" e "Ver música".

## 0.32.1 — 29/09/2026

### Correções
- Em Perfil › Meus dados, "Salvar" mostrava "Dados atualizados." e a tela
  continuava aberta. Agora ela fecha depois de salvar — inclusive quando se
  chega nela pelo "Complete seu perfil" da apresentação.

## 0.32.0 — 29/09/2026

### Novidades
- No fim da apresentação do Pauta, "Complete seu perfil": escolher a foto ali
  mesmo e ir preencher a data de nascimento e o gênero. Só aparece para quem
  ainda não tem foto ou data de nascimento, e dá para deixar para depois.

### Melhorias
- A apresentação do primeiro acesso passou a ser para todos, inclusive quem
  lidera a equipe, e começa sem o "Agora não". Dentro dela, "Pular" continua
  valendo, e ela segue em Perfil › Ajuda.

### Correções
- Na parada "Informe sua disponibilidade", a tela ficava escura por alguns
  segundos e o texto aparecia sem destacar nada. Agora o atalho é destacado.

## 0.31.0 — 29/09/2026

### Melhorias
- Sugerir uma música ficou mais rápido: o motivo agora é opcional. Acima do
  campo há frases prontas — "Letra bíblica", "Música animada", "Boa para
  adoração", "Fácil de aprender", "A igreja já conhece" — que um toque
  escreve no campo e outro toque tira. Dá para completar à mão.
- Sugestão enviada sem motivo aparece sem linha em branco na lista, na
  montagem das músicas da escala e na tela da sugestão.

## 0.30.0 — 28/09/2026

### Novidades
- Grupo do WhatsApp: em Gerenciar equipe, quem lidera vincula o grupo do
  louvor colando um código nele. Depois, "Enviar para o grupo", na tela da
  escala publicada, manda a escala para lá pelo número do Pauta — o mesmo
  texto do botão de compartilhar. Só aparece quando o envio está ligado.

### Melhorias
- A política de privacidade explica o envio da escala ao grupo do WhatsApp
  pelo número do Pauta: só quando a liderança pede, e sem ler as conversas.

## 0.29.1 — 28/09/2026

### Correções
- Criar equipe agora leva ao Início logo depois de criar, já com a equipe
  nova escolhida. Antes a tela ficava parada, e tocar de novo criava outra
  equipe com o mesmo nome.

## 0.29.0 — 28/09/2026

### Melhorias
- A chave de assistente de IA com "Também criar escalas" agora também põe as
  músicas nas escalas; os textos da chave, da lista de chaves, da Ajuda e da
  política de privacidade dizem isso.

## 0.28.0 — 28/09/2026

### Novidades
- "Também criar escalas" ao criar a chave de assistente de IA, só para quem
  lidera: o assistente monta as escalas do mês a partir de uma imagem ou
  texto, sempre em rascunho. Publicar continua sendo no app.
- Selo "Cria escalas" na lista de chaves.
- Ajuda: "Posso cadastrar a escala do mês mandando uma imagem para a IA?".

### Melhorias
- Política de privacidade descreve a conexão que também cria escalas.

## 0.27.0 — 26/09/2026

### Novidades
- Relatórios com o período escolhido (últimos meses ou datas marcadas) e
  filtro por dia da semana.
- Participação por função: quem serviu, quem não pôde e quem ficou livre,
  incluindo quem sabe a função e não foi chamado.
- Aba "Por pessoa" em "Quem não pode", para quem lidera.

### Melhorias
- Participação ordenada de quem mais serviu para quem menos.

## 0.26.0 — 26/09/2026

### Novidades
- Perfil › Segurança › Assistentes de IA: criar a chave (com senha e prazo),
  vê-la uma vez com o comando do Claude Code, e a lista com último uso, prazo
  e revogar.

### Melhorias
- O motivo de quem avisou que não pode fica visível só para quem lidera; o
  campo avisa isso.
- Política de privacidade fala dos assistentes de IA.

## 0.25.0 — 23/09/2026

### Novidades
- Excluir a própria conta, em Perfil › Meus dados.
- Passar a posse da equipe, na ficha do integrante.
- Política de privacidade, termos de uso e página de exclusão de conta no
  site, com o aviso no cadastro.

### Melhorias
- Idade mínima de 13 anos na data de nascimento.
- Música copiada de outra equipe não traz mais a letra digitada por ela.

## 0.24.0 — 23/09/2026

### Novidades
- "Sair sem salvar?" em todos os formulários (voltar, barra lateral e F5 na
  Web).
- Quem está escalado e avisou que não pode aparece na Home, na agenda e na
  escala, com "Substituir".
- Letra com A−/A+, tela sempre ligada e "Próxima".
- "Esqueci minha senha", "Esta semana na equipe" na Home e filtro de
  rascunhos na agenda.

### Melhorias
- Montagem da escala mais direta: contagem nas abas, momento à vista no
  seletor e "Copiar de Manhã".
- Web mais acessível: leitor de tela, navegação por teclado, anel de foco e
  título da aba por tela.
- Tour de boas-vindas mais curto, com seis paradas.

### Correções
- Toque duplo não pula mais etapa ao criar a escala.
- Avisos não cobrem mais a barra de ação.

## 0.23.0 — 22/09/2026

### Novidades
- Excluir música, com confirmação; quando ela já entrou em escala, o app
  oferece arquivar.
- "Ver no repertório" na sugestão ligada a uma música.

## 0.22.0 — 19/09/2026

### Melhorias
- O pedido de biometria aparece sobre a tela de abertura do app, e não mais
  sobre o formulário de login (parecia que o app tinha deslogado).

## 0.21.0 — 19/09/2026

### Melhorias
- O aviso de versão nova confere de novo ao voltar ao app e ao tocar na
  notificação de atualização.

### Correções
- Um teste da Home dependia do relógio e quebrava a geração do APK.

## 0.20.0 — 18/09/2026

### Melhorias
- Aceitar uma sugestão que veio do Spotify cadastra a música direto, sem
  buscá-la de novo.

### Correções
- `pubspec.yaml` sem BOM e com os acentos dos comentários de volta.

## 0.19.0 — 18/09/2026

### Novidades
- Entrar com biometria (Android).
- Senha salva e sugerida pelo gerenciador de senhas do aparelho e do
  navegador.

### Melhorias
- A sessão se renova sozinha e sobrevive à falta de rede — antes, abrir o app
  sem sinal podia deslogar.

## 0.18.0 — 18/09/2026

### Novidades
- Boas-vindas e tour pela interface no primeiro acesso de quem é integrante.
- Central de Ajuda, com perguntas frequentes, em Perfil › Ajuda.

## 0.17.1 — 17/09/2026

### Correções
- Os dois cultos voltam a aparecer no celular, na faixa de horários.
- "Voltar" com o teclado aberto só fecha o teclado.
- Tocar num dia de "Quem não pode" só mostra quem não pode.

## 0.17.0 — 17/09/2026

### Melhorias
- Revisão visual do app inteiro no padrão da tela da música: cabeçalho de
  detalhe, botão principal no rodapé, folhas no celular e diálogos no
  monitor, e horas de 15 em 15 minutos.
- Gerenciar equipe em dois grupos; Análise e Uso do repertório numa tela com
  abas.

## 0.16.1 — 17/09/2026

### Melhorias
- O tom desta escala também é escolhido numa lista; textos mais diretos.

## 0.16.0 — 16/09/2026

### Melhorias
- Tela da música na ordem do ensaio: tom, tipo e andamento, temas, Preparação
  (Cifra, Letra, YouTube e Spotify) e a letra completa.
- O tom é escolhido numa grade com os 34 tons, e não mais digitado.

## 0.15.2 — 14/09/2026

### Melhorias
- No texto do WhatsApp, o momento do culto é dito uma vez para as músicas
  seguidas.

## 0.15.1 — 14/09/2026

### Melhorias
- As músicas novas viram o atalho "Músicas novas" na Home, no lugar da lista.

## 0.15.0 — 14/09/2026

### Novidades
- O seletor da escala mostra quando cada música foi cantada e quantas vezes.
- Sugestões do Pauta por momento do culto.
- Análise do repertório e histórico de uso na tela da música (para quem
  lidera).

### Melhorias
- Diagnóstico de conexão reescrito para quem usa o app.

## 0.14.0 — 12/09/2026

### Novidades
- Hinários: o número do hino em qualquer livro (Cantor Cristão, HCC, Harpa
  Cristã), com um principal.
- Momento do culto em cada música da escala, na tela e no texto do WhatsApp.

## 0.13.0 — 12/09/2026

### Melhorias
- Texto do WhatsApp mais curto, no formato que a equipe já usava no grupo.
- O link da letra deixa de ser obrigatório para sugerir uma música.
- O motivo de uma ausência se corrige por dia.

## 0.12.0 — 11/09/2026

### Novidades
- A sugestão traz onde encontrar a música: letra ou cifra, Spotify e
  YouTube.

### Melhorias
- Lista de sugestões compacta, com uma tela própria para aceitar ou recusar.

## 0.11.0 — 11/09/2026

### Melhorias
- Calendário da agenda com os dias pintados e um traço por compromisso.
- Um botão só, "+ Nova", para escala ou evento.
- Da música da escala para o repertório em um toque.
- Escala com a foto de quem está escalado e "Ver mais N integrantes".

## 0.10.0 — 09/09/2026

### Novidades
- Repertório "definido na hora", para o culto em que as músicas saem no
  momento.

### Melhorias
- Criar escala mais curto: o dia vem da grade de cultos e os campos raros
  ficam recolhidos; "paleta de roupas".

## 0.9.0 — 09/09/2026

### Novidades
- Eventos da equipe (reunião, ensaio geral, confraternização) na agenda.

### Melhorias
- A Home deixa de listar escalas; atalho para Minha disponibilidade.

## 0.8.0 — 09/09/2026

### Melhorias
- A agenda ganha o visual da Home e o recorte "Minhas escalas".

## 0.7.0 — 09/09/2026

### Novidades
- Agenda mensal com calendário e os compromissos de cada dia.

## 0.6.0 — 09/09/2026

### Novidades
- Início (Home): a primeira tela responde "quando eu toco?".

## 0.5.0 — 08/09/2026

### Novidades
- Notificações push; tocar no aviso abre a escala certa, na equipe certa.

## 0.4.0 — 08/09/2026

### Melhorias
- A próxima escala ganha uma manchete em destaque, e a lista embaixo fica em
  degraus.

## 0.3.0 — 07/09/2026

### Melhorias
- Louve! passa a se chamar Pauta.

### Correções
- Um comentário no `colors.xml` quebrava o build do Android.

## 0.2.0 — 06/09/2026

Primeira versão distribuída como APK.

### Novidades
- Agenda com as escalas da equipe e as datas da grade ainda sem escala.
- Escalas com um ou mais cultos, ensaio, local, observações e ministrante.
- Escalação com as regras da banda (um instrumento por pessoa, técnica fora
  da banda), recado individual e convidados de fora.
- Rascunho e publicação, histórico de alterações e edição simultânea
  protegida.
- Repertório: cadastro, busca no Spotify e em outras equipes, temas, hinos,
  música nova e arquivo.
- Músicas por culto na escala, com tom desta escala; criar a escala emenda
  em escalar a equipe e escolher as músicas.
- Sugestões de música pela equipe.
- Minha disponibilidade e o calendário "Quem não pode".
- Ficha do integrante, aniversários, promover a líder e redefinir senha.
- Perfil com dados, senha e foto; compartilhar a escala no WhatsApp.
- Versão Web responsiva, com barra lateral no computador.

### Correções
- O título vazio de outra escala não derruba mais a tela.
- Testes que dependiam do relógio da máquina.
