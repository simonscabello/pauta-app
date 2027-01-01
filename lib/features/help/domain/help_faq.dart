/// Uma pergunta da Central de Ajuda.
///
/// [answer] aceita um único realce: `**assim**` sai em negrito. Serve para os
/// nomes que a pessoa procura na tela ("**Minha disponibilidade**"), e para
/// nada além disso — resposta que precisa de lista ou link é resposta longa
/// demais para esta tela.
class FaqEntry {
  const FaqEntry({required this.question, required this.answer});

  final String question;
  final String answer;
}

/// As perguntas frequentes, na ordem em que a pessoa costuma precisar delas.
///
/// **Cada resposta descreve o app como ele é hoje**, conferida no código e na
/// tela: nome dos botões, onde ficam, o que acontece. Mudou uma tela, mude a
/// resposta junto — uma ajuda que manda procurar um botão que não existe é
/// pior do que nenhuma. Pergunta nova é uma entrada a mais nesta lista.
const helpFaq = <FaqEntry>[
  FaqEntry(
    question: 'Como vejo minhas próximas escalas?',
    answer: 'Em **Início**, o cartão em destaque mostra a sua próxima escala: '
        'o dia, o horário, a sua função e o ensaio. Toque nele para ver a '
        'escala completa.\n\n'
        'A lista de todas as suas vem no atalho **Minhas escalas**, logo '
        'abaixo do cartão. Na **Agenda** fica o mês da equipe inteira, e '
        'os dias e as escalas em que você está aparecem em lima.',
  ),
  FaqEntry(
    question: 'Onde encontro as músicas que preciso preparar?',
    answer: 'Abra a sua escala (pelo cartão de **Início** ou pela **Agenda**) '
        'e desça até **Músicas**. Toque em uma música para ver o tom '
        'combinado para aquela escala, a letra, a cifra e os links de vídeo e '
        'áudio.\n\n'
        'Se a lista estiver vazia, quem ministra ou quem lidera ainda não '
        'definiu as músicas. '
        'Em **Início**, o atalho **Músicas novas** mostra as que a equipe está '
        'aprendendo.',
  ),
  FaqEntry(
    question: 'Onde encontro letras e cifras?',
    answer: 'Toque em uma música, na escala ou no **Repertório**. Ali aparecem '
        '**Cifra**, **Letra**, **YouTube** e **Spotify**. Quando a letra ou a '
        'cifra está guardada no Pauta, ela abre no próprio aplicativo; os '
        'outros abrem no site ou no aplicativo de cada um.\n\n'
        'A cifra guardada abre no tom combinado para a escala (ou no tom da '
        'equipe, pelo Repertório). Embaixo da cifra flutua uma barra: **Tom** '
        'sobe e desce meio tom, ou vai direto a um dos doze, só para você (o '
        'aparelho lembra o tom na próxima vez que abrir a música), e '
        '**Opções** tem **Aparência da leitura**, com **Acordes em graus**. A '
        'barra some enquanto você lê; toque na letra para ela voltar (no topo '
        'e no fim da música ela volta sozinha). Quando a música tem mais de uma versão da cifra, **Versão da cifra**, nas mesmas **Opções**, troca entre elas; quem lidera cria versões ali mesmo, sem mexer na original. Quem lidera guarda a cifra em **Editar música**, '
        'na aba **Cifra**, dizendo de onde ela vem. Com o link da cifra '
        'na música, **Abrir no Cifra Club** leva ao site: copie a cifra lá, '
        'volte e toque em **Colar cifra**.\n\n'
        'Aberta pela escala, a cifra muda sozinha quando quem lidera ou quem '
        'ministra troca o tom (no próprio leitor, em **Usar … para '
        'todos**). **Rolagem**, na barra, rola a letra sozinha, na velocidade '
        'que você escolher, e **Aparência da leitura**, em **Opções**, muda o '
        'tamanho da letra, '
        'o fundo e a cor dos acordes; o tamanho também muda com dois dedos, '
        'em pinça, sobre a letra ou a cifra. A música com BPM tem também, na barra, o botão com o número, '
        'que toca o click no andamento da equipe (ele para com a tela '
        'bloqueada ou o Pauta em segundo plano); quem lidera grava o BPM em '
        '**Editar música**, na aba **Tom**, e **Bater o tempo** acha o número no toque. As suas escalas publicadas dos próximos 30 dias (e as do '
        'mês seguinte, para quem lidera) ficam guardadas no aparelho com '
        'letras e cifras, e abrem mesmo sem conexão — assim como qualquer '
        'outra escala que você abrir com internet. Embaixo das músicas, a '
        'escala diz se está **Disponível sem internet**; se faltar alguma '
        'música, toque em **Guardar agora** antes de sair de casa. No '
        'navegador e no iPhone, o Pauta também abre sem internet depois de '
        'aberto uma vez com rede.\n\n'
        'Uma porta apagada (ou "Sem link") quer dizer que a equipe ainda não '
        'cadastrou aquele material.',
  ),
  FaqEntry(
    question: 'Toco com capotraste ou pedal. O leitor ajuda?',
    answer: 'Com capotraste, toque em **Tom**, na barra embaixo da cifra, e em '
        '**Capotraste**, e escolha a casa. A barra passa a dizer **Capo 4 · '
        'soa B**, e a cifra mostra as '
        'formas que você toca. Vale só para você, em qualquer escala com a '
        'música, e não muda o tom da equipe.\n\n'
        'Um pedal Bluetooth ou um teclado também passam a página: Page Down, '
        'seta para baixo ou espaço descem; Page Up ou seta para cima sobem. '
        'Aberto pela escala, as setas para os lados trocam de música (na tela, '
        'são as setas do alto, ou arraste a letra para o lado com o dedo), e '
        'no fim de uma o pedal já passa para a próxima.',
  ),
  FaqEntry(
    question: 'Posso anotar algo só para mim numa música?',
    answer: 'Pode. Abra a música e toque em **Minha anotação**: escreva o que '
        'quiser lembrar, como uma entrada ou uma virada. Só você vê, e a '
        'anotação aparece também na cifra e na letra, embaixo do título.\n\n'
        'Para algo que vale só num culto, como o texto que você vai ler antes '
        'da música, abra a música pela escala e toque em **Minha anotação '
        'nesta escala**. Também só você vê, e ela aparece no leitor antes da '
        'outra, mesmo sem internet.',
  ),
  FaqEntry(
    question: 'Vou ministrar. Posso escolher as músicas?',
    answer: 'Pode. Quando a escala é publicada com você ministrando, abra a '
        'escala e toque em **Escolher músicas** (ou **Editar**, ao lado de '
        '**Músicas**). Você escolhe do repertório da equipe, muda a ordem, o '
        'tom desta escala, o momento e o recado de cada música. No leitor, '
        '**Usar … para todos** muda o tom para a equipe inteira.\n\n'
        'A música que ainda não está no repertório você sugere, e quem lidera '
        'cadastra. Quem serve, a data e o ensaio continuam com quem lidera.',
  ),
  FaqEntry(
    question: 'Dá para ver minhas escalas no calendário do celular?',
    answer: 'Dá. Em **Perfil**, toque em **Escalas no calendário** e em '
        '**Gerar link**. Copie o link e cole no Google Agenda (no computador, '
        'em **Outras agendas › Do URL**) ou no iPhone (**Ajustes › Calendário '
        '› Contas › Adicionar Calendário Assinado**). As suas escalas e os '
        'ensaios aparecem lá e se atualizam sozinhos.\n\n'
        'Quem tiver o link vê as suas escalas. Se ele escapar, toque em '
        '**Gerar outro link**: o antigo para de funcionar.',
  ),
  FaqEntry(
    question: 'Como ajusto o metrônomo?',
    answer: 'Na letra ou na cifra de uma música com BPM, o botão com o número, '
        'na barra de baixo, liga e desliga o click; na página da música, tocar em '
        '**Andamento** abre o metrônomo no BPM dela. Em **Opções**, na mesma barra, **Metrônomo** abre o '
        'metrônomo inteiro: **−** e **+** mudam o BPM (segure para pular de 5 '
        'em 5) e **Bater o tempo** acha o número no toque, só daquela vez; cada tempo alterna entre normal, acento e mudo (o que soa '
        'acende em verde-limão), a subdivisão se escolhe pela figura rítmica, e '
        'em **Ritmo** e **Som** ficam a contagem de entrada, o timbre e os '
        'volumes (e, onde o aparelho deixa, a saída de áudio).\n\n'
        'BPM e compasso são da música, para a equipe toda: quem lidera grava em '
        '**Editar música** (aba **Tom**) ou em **Salvar … bpm na música**, depois de acertar '
        'no ensaio. O resto cada um escolhe no seu aparelho, e ele lembra por '
        'música. Para estudar sem música, use **Perfil › Ferramentas › Metrônomo**. O click '
        'para com a tela bloqueada ou o Pauta em segundo plano.\n\n'
        'Quem cuida do click no culto tem, na escala, **Click** ao lado de '
        '**Modo culto**: as músicas do culto em ordem, cada uma com o metrônomo '
        'inteiro, anterior e próxima dos lados do **Tocar** e, no tablet deitado '
        'ou no computador, a letra ao lado, que rola sozinha como no leitor e, '
        'arrastada para o lado, troca de música. Trocar de música para o click.',
  ),
  FaqEntry(
    question: 'Como informo minha disponibilidade?',
    answer: 'Abra **Minha disponibilidade**: ela fica em **Início**, em '
        '**Minha participação**, e no **Perfil**. Toque em **Escolher dias**, marque '
        'no calendário os dias em que você não pode servir (podem ser vários), '
        'escreva o motivo se quiser e toque em **Avisar**.\n\n'
        'Avise antes de a escala sair. Os dias que já têm escala publicada '
        'ficam apagados no calendário: para um deles, fale com quem lidera a '
        'equipe. Se você está na escala desse dia, use **Imprevisto** '
        'na própria escala.\n\n'
        'Para voltar a ficar disponível, toque no X ao lado do dia. Para mudar '
        'o motivo, toque no próprio dia. Não pode toda quarta? Marque uma e '
        'toque em **Repetir toda quarta**.\n\n'
        'Pode todos os dias do mês que vem? Toque em **Posso**, na mesma tela, '
        'sem marcar nada: quem lidera fica sabendo que você já respondeu.\n\n'
        'Os líderes veem esses dias na hora de montar as escalas, e o motivo '
        'fica só com eles. Manter tudo atualizado evita que você seja '
        'escalado num dia em que não pode.',
  ),
  FaqEntry(
    question: 'Como confirmo que vou servir?',
    answer: 'Abra a escala em que você está: logo abaixo da data aparece '
        '**Você confirma presença?**. Toque em **Confirmo**.\n\n'
        'A escala é montada com os dias em que cada um avisou que não pode, '
        'então a resposta esperada é confirmar. Se surgir algo depois, toque '
        'em **Imprevisto**: quem lidera recebe o aviso e procura '
        'alguém no seu lugar. Você continua na escala até ser substituído.\n\n'
        'Depois de confirmar, a linha dos cultos no topo da escala mostra '
        '**Confirmado**. Toque nela para mudar a resposta até o culto '
        'começar. A equipe '
        'vê quem confirmou e quem teve um imprevisto. Quem não respondeu recebe '
        'um lembrete dois dias antes.\n\n'
        'Quando o aviso da escala ou o lembrete traz o botão **Confirmo**, dá '
        'para responder sem abrir o Pauta. Sem o botão, toque no aviso para '
        'abrir a escala e confirme nela.\n\n'
        'O ensaio faz parte da escala: quem confirma o culto já está '
        'confirmado no ensaio.\n\n'
        'Sem internet, a resposta fica no aparelho. '
        'Você pode trocar ou desfazer a escolha enquanto ela aguarda envio.',
  ),
  FaqEntry(
    question: 'Um colega não pode servir. Posso entrar no lugar?',
    answer: 'Pode se oferecer. Quando alguém avisa que surgiu um imprevisto, a '
        'escala '
        'mostra, para quem não está nela, **Posso cobrir**. Toque, e quem '
        'lidera recebe o aviso para aprovar a troca.\n\n'
        'Você entra nas mesmas funções quando a liderança aprovar. Até lá dá '
        'para **Desistir** na mesma faixa.',
  ),
  FaqEntry(
    question: 'Como elogio um colega?',
    answer: 'Depois do culto, abra a escala: quem serviu nela vê **Elogios** '
        'e o botão **Elogiar**. Escolha a pessoa, toque numa frase pronta ou '
        'escreva a sua, e mande. A equipe inteira vê o elogio, e quem recebe '
        'é avisado no celular. São até três por escala.\n\n'
        'No dia do aniversário de alguém, em **Equipe › Aniversários**, toque '
        'em **Dar parabéns**. Os elogios que você recebeu ficam em '
        '**Início › Elogios**.\n\n'
        'Quem escreveu pode apagar o próprio elogio, e a liderança apaga '
        'qualquer um. Se algum for ofensivo, toque no ⋮ e em **Denunciar**.',
  ),
  FaqEntry(
    question: 'Como acompanho os compromissos da equipe?',
    answer: 'Na **Agenda**. Os dias pintados no calendário têm compromisso: as '
        'escalas, com o horário do ensaio quando houver, e os eventos da '
        'equipe, como reuniões e confraternizações. Toque num dia para ver o '
        'que está marcado; logo abaixo ficam os próximos compromissos.',
  ),
  FaqEntry(
    question: 'Não acho uma função do app. Onde ela fica?',
    answer: 'Em **Início**, toque em **Tudo no Pauta**: ele mostra tudo o que '
        'o app faz, em grupos, com uma busca no topo. Escreva o que procura '
        '(por exemplo, "metrônomo" ou "cifra") e toque no resultado.',
  ),
  FaqEntry(
    question: 'Como sugiro uma música?',
    answer:
        'Abra **Sugestões de músicas** (na aba **Equipe**, na barra lateral do computador '
        'ou em **Início › Tudo no Pauta**) e toque em '
        '**Sugerir**. Procure a música, escolha se ela é para o repertório ou '
        'para uma data e conte por que ela faria bem à equipe — essa parte é '
        'obrigatória. Os links de letra, Spotify e YouTube são opcionais.\n\n'
        'Os líderes respondem, e você acompanha em **Sugestões de músicas**, nas abas '
        '**Abertas** e **Encerradas**. Também dá para sugerir pelo '
        '**Repertório** (quem lidera acha em **⋮ › Sugerir música**).',
  ),
  FaqEntry(
    question: 'Não estou recebendo notificações. O que faço?',
    answer: 'Abra o **Perfil** e confira se **Avisos no celular** (ou **Avisos '
        'neste navegador**) está ligado. Se aparecer "Bloqueado", libere as '
        'notificações do Pauta nos ajustes do celular ou do navegador. No '
        'iPhone, os avisos só chegam com o Pauta na tela de início.\n\n'
        'Se falta só um tipo de aviso, veja em **Perfil › Escolher avisos** se '
        'ele está desligado.\n\n'
        'O que já foi avisado fica no sino do **Início**, por 30 dias, mesmo '
        'com os avisos desligados.\n\n'
        'Se ainda assim nada chegar, saia da conta e entre de novo: isso '
        'registra o seu celular outra vez. Lembre que só as escalas já '
        'publicadas pelos líderes geram aviso.',
  ),
  FaqEntry(
    question: 'Como escolho quais avisos recebo?',
    answer: 'Em **Perfil › Escolher avisos**, desligue os tipos que você não '
        'quer: lembretes, músicas, eventos da equipe e outros. A escolha vale '
        'para todos os seus aparelhos e equipes. Escala publicada, mudada ou '
        'cancelada sempre avisa.\n\n'
        'O que você desligar não toca, mas continua na lista do sino, no '
        '**Início**.',
  ),
  FaqEntry(
    question: 'Como recebo os avisos pelo WhatsApp?',
    answer: 'Abra **Perfil › Avisos pelo WhatsApp** e toque em **Ativar**. '
        'O WhatsApp abre numa conversa com o Pauta com a mensagem pronta: é '
        'só enviar para ligar os avisos.\n\n'
        'Na semana de cada escala sua, na segunda de manhã, chega o pedido de '
        'confirmação, e você toca em **Confirmo** direto na conversa. Na '
        'véspera chega um lembrete. Imprevisto se avisa pela escala, no app.\n\n'
        'Para parar, abra **Perfil › Avisos pelo WhatsApp** e toque em '
        '**Desligar**, ou responda **SAIR** no WhatsApp.',
  ),
  FaqEntry(
    question: 'Posso fazer parte de mais de uma equipe?',
    answer: 'Sim. A mesma conta pode participar de mais de uma equipe. Quando '
        'isso acontece, o nome da equipe aparece no topo de **Início** e da '
        '**Agenda**: toque nele para trocar. No **Perfil**, a linha da equipe '
        'também faz a troca.\n\n'
        'Escalas, músicas e disponibilidade são separadas por equipe. Confira '
        'qual equipe está selecionada antes de marcar seus dias.',
  ),
  FaqEntry(
    question: 'Esqueci minha senha. Como entro?',
    answer: 'Na tela de entrada, toque em **Esqueci minha senha** e informe o '
        'e-mail da sua conta. Chega um código de 6 números, que vale 15 '
        'minutos: digite o código e a senha nova, e o Pauta já entra. Se o '
        'e-mail não aparecer, confira a caixa de spam.\n\n'
        'Sem acesso ao e-mail? Na mesma tela, toque em **Peça a quem '
        'lidera**: quem lidera a sua equipe cria uma senha temporária, e o '
        'Pauta já mostra o recado pronto para mandar pelo WhatsApp. Não crie '
        'outra conta: as suas escalas estão na que você já tem.',
  ),
  FaqEntry(
    question: 'Como altero meus dados ou preferências?',
    answer: 'Tudo fica no **Perfil**:\n\n'
        '**Meus dados**: nome, e-mail, data de nascimento e gênero.\n'
        '**Foto**: toque na sua foto, no alto da tela.\n'
        '**Alterar senha**: você vai precisar da senha atual.\n'
        '**Aparência**: Claro, Escuro ou Sistema (igual ao do aparelho).\n'
        '**Avisos no celular** e **Escolher avisos**: se tocam, e quais.\n\n'
        'As funções que você exerce e o telefone da equipe são cadastrados '
        'pelos líderes.',
  ),
  FaqEntry(
    question: 'Como conecto um assistente de IA, como o Claude?',
    answer: '**Claude no navegador e no celular, e ChatGPT**: adicione um '
        'conector personalizado com o endereço '
        '**https://api.pautalouvor.com.br/mcp**. O assistente abre o Pauta '
        'para você entrar com a sua conta e permitir o acesso. Para ele '
        'também gravar, marque **Também criar escalas** nessa tela.\n\n'
        'Para o **Claude Code**, o Cursor e o VS Code, use uma chave: no '
        '**Perfil**, abra **Assistentes de IA** e toque em **Criar '
        'chave**. Dê um nome, escolha a validade e confirme com a sua senha. '
        'De preferência no computador: é lá que a chave vai ser colada, e ela '
        'aparece uma vez só.\n\n'
        '**Claude Code**: copie o comando que o Pauta mostra e cole no '
        'terminal. Depois, é só perguntar, por exemplo, "Quais são as minhas '
        'próximas escalas?".\n'
        '**Cursor, VS Code e outros**: adicione um servidor MCP do tipo HTTP '
        'com o endereço e o cabeçalho que o Pauta mostra.\n\n'
        'O assistente consulta o que você já vê no app. Ele só grava alguma '
        'coisa com **Também criar escalas**, e sempre a seu pedido. Para quem '
        'lidera: monta, edita e publica escalas, põe as músicas e a ordem do '
        'culto nelas, cadastra e edita músicas do repertório e marca quem não '
        'pode. Para quem ministra: as músicas e a ordem do culto da própria '
        'escala, depois de publicada. Para todos: responde a sua presença e '
        'grava as suas anotações.\n\n'
        'Para desconectar, abra **Perfil › Segurança › Assistentes de IA**: '
        'no menu da chave, **Revogar chave**; em **Conectados pelo '
        'navegador**, **Desconectar**. Trocar a senha desconecta todos os '
        'assistentes de uma vez. A liderança pode desligar os assistentes '
        'para a equipe toda em **Equipe › Dados da equipe**.',
  ),
  FaqEntry(
    question: 'Como excluo minha conta?',
    answer: 'No **Perfil**, abra **Meus dados** e toque em **Excluir minha '
        'conta**, no fim da tela. O Pauta mostra o que acontece antes de '
        'pedir a sua senha.\n\n'
        'Você sai das próximas escalas; as que já aconteceram continuam na '
        'equipe, com o seu nome trocado por "Ex-integrante". Não há como '
        'desfazer.\n\n'
        'Se você é o dono de uma equipe em que há outras pessoas com conta, '
        'passe a posse antes: abra o integrante que vai cuidar da equipe e '
        'toque em **Passar a posse**.',
  ),
];

/// As perguntas de quem lidera. Aparecem na Ajuda só para OWNER e LEADER,
/// depois das da equipe: a Ajuda falava só com o integrante, e montar,
/// publicar e redefinir a senha de alguém são as dúvidas de quem começa a
/// liderar.
///
/// A mesma regra da lista acima: cada resposta descreve o app de hoje.
const leaderHelpFaq = <FaqEntry>[
  FaqEntry(
    question: 'Como monto a escala de um domingo?',
    answer: 'Na **Agenda**, toque em **Nova** e escolha **Nova escala**. O dia já '
        'vem com a próxima data da grade de cultos. Depois de criar, o Pauta '
        'leva você para **Escalar equipe** e, dali, para as músicas. Ao '
        'escolher quem serve em cada função, os **Sugeridos** aparecem no '
        'topo, com o motivo, como há quantas semanas a pessoa não serve.\n\n'
        'Para preparar o mês de uma vez, toque na linha **datas sem escala** da '
        'Agenda e, na lista que abre, em **Criar os rascunhos destas datas**.',
  ),
  FaqEntry(
    question: 'O Pauta monta as escalas do mês para mim?',
    answer: 'Monta. Na **Agenda**, embaixo da linha **datas sem escala**, toque em '
        '**Montar (o mês) com o copiloto**: o copiloto distribui a equipe por '
        'todas as datas pelo cadastro de funções, por quem avisou que não '
        'pode e pelo rodízio. Revise, troque quem quiser e toque em **Salvar '
        'rascunhos**. A equipe só vê depois que você publicar.\n\n'
        'O que o cadastro não diz vai em **Equipe › Regras da escala**: duas '
        'pessoas que nunca ficam na mesma escala, duas que vão juntas e '
        'quantas escalas no mês alguém pode ter, no máximo. O copiloto e os '
        '**Sugeridos** seguem as regras; escalar à mão continua livre, e a '
        'proposta e a tela de escalar avisam quando a escolha quebra uma '
        'delas.',
  ),
  FaqEntry(
    question: 'Quando a equipe vê a escala?',
    answer: 'Só depois de publicada. Toda escala nasce como **rascunho**: dá '
        'para montar com calma, e a equipe não vê nada pela metade. Quando '
        'estiver pronta, toque em **Publicar**, no pé da escala.\n\n'
        'Publicar avisa quem está escalado. As músicas podem vir depois. Para '
        'mandar ao grupo, use **Compartilhar**, no topo da escala publicada.\n\n'
        'Montou o mês inteiro? Na **Agenda**, em **Rascunhos**, toque em '
        '**Publicar os … rascunhos** para publicar todos de uma vez.',
  ),
  FaqEntry(
    question: 'Alguém avisou que não pode. Como troco?',
    answer: 'O aviso aparece em **Início**, no atalho **Avisos**, e na linha '
        'da escala na **Agenda**. Toque nele (ou em **Substituir**, dentro da escala): a escalação abre '
        'com a pessoa em destaque. Toque em **Tirar de todas as funções**, '
        'escolha quem entra e salve.\n\n'
        'Se a pessoa ministrava, lembre de escolher quem ministra no lugar.\n\n'
        'Vale o mesmo para quem tocou em **Imprevisto** na escala '
        'publicada: '
        'você recebe o aviso e a escala mostra **Substituir**. Se alguém se '
        'ofereceu para cobrir, aparece **Aprovar** com o nome da pessoa.',
  ),
  FaqEntry(
    question: 'Como mando a escala para quem não usa o Pauta?',
    answer: 'Abra a escala publicada, toque nos três pontinhos e em **Link '
        'público**. O link abre no navegador, sem conta, com quem serve, os '
        'horários e as músicas, e dá para imprimir por ele.\n\n'
        'Para não mostrar os nomes de quem serve, desligue **Mostrar quem '
        'serve**: a página fica só com os horários e as músicas.\n\n'
        'Ele sempre mostra a escala como está agora e para de abrir uma '
        'semana depois do culto. Para fechar antes, toque em **Desativar '
        'link**.',
  ),
  FaqEntry(
    question: 'Como avalio como foi o culto?',
    answer: 'Depois que o culto começa, a escala abre com **Como foi a '
        'escala?** e o botão **Avaliar escala**. No Início, o atalho **Avaliar '
        'escalas** conta as das últimas duas semanas e mostra, mês a mês, as '
        'que você ainda não avaliou. Dê de 1 a 5 em cada pergunta, escreva o que '
        'deu certo e o que melhorar e, se quiser, avalie cada pessoa que '
        'serviu. Tudo é opcional.\n\n'
        'Só quem lidera a equipe naquele momento lê a avaliação. Quem entrar '
        'na liderança depois não vê, e a equipe nunca vê. Os números ajudam os '
        '**Sugeridos** e o Copiloto de Escalas; os textos não saem do Pauta. '
        'A média e as notas de cada pessoa ficam na ficha dela, em '
        '**Integrantes**.',
  ),
  FaqEntry(
    question: 'Como ponho oração, avisos e pregação na escala?',
    answer: 'Nas músicas da escala, toque em **Oração, avisos…** no culto, '
        'escolha um nome ou escreva outro e, se quiser, um detalhe, como quem '
        'vai pregar. Depois arraste para o lugar entre as músicas.\n\n'
        'É opcional. A ordem aparece na escala da equipe e no texto de '
        '**Compartilhar escala**.',
  ),
  FaqEntry(
    question: 'Como mudo a ordem das músicas e dos momentos?',
    answer: 'Nas músicas da escala, elas ficam separadas por momento. Arraste '
        'a música pela alça para mudar a ordem; solta embaixo de outro '
        'momento, ela passa a ser dele. As setas ao lado do nome do momento '
        'sobem ou descem o momento inteiro, com as músicas.',
  ),
  FaqEntry(
    question: 'Como uso as mesmas músicas de manhã e à noite?',
    answer: 'Nas músicas da escala, monte o primeiro culto. No culto que '
        'ficou vazio aparece **Copiar de Manhã**: as músicas vêm na mesma '
        'ordem, com o momento e o tom. Depois ajuste o que mudar.',
  ),
  FaqEntry(
    question: 'Posso cadastrar a escala do mês mandando uma imagem para a IA?',
    answer: 'Pode. No Claude ou no ChatGPT, conecte o Pauta pelo endereço '
        'do servidor e marque **Também criar escalas** ao permitir o acesso. '
        'No Claude Code, abra **Perfil › Assistentes de IA**, toque em '
        '**Criar chave** e ligue **Também criar escalas**. Veja **Como '
        'conecto um assistente de IA, como o Claude?**. Depois, mande ao '
        'assistente a imagem '
        '(ou o texto) da escala do mês e peça para cadastrar.\n\n'
        'Ele confere cada nome e cada função com a equipe e pergunta o que '
        'não tiver certeza — apelidos, instrumento não informado, quem avisou '
        'que não pode. Só cria depois que você confirmar, e **como '
        'rascunho**: nada chega à equipe até a escala ser publicada — no app, '
        'em **Publicar**, ou pedindo ao assistente, que mostra a escala antes.'
        '\n\n'
        'Também dá para pedir mudanças numa escala que já existe, rascunho ou '
        'publicada: "Troca o baixo do dia 18 pelo Joniel." Ele mostra o que vai '
        'mudar e só grava depois da sua confirmação; quem está na escala recebe '
        'os mesmos avisos de quando a mudança é feita no app.\n\n'
        'Quando as músicas saírem, é só pedir: "Põe Estou Seguro nos dízimos '
        'de domingo de manhã." Vale também para escala já publicada, e aí '
        'quem está escalado recebe o aviso de que as músicas saíram. A ordem '
        'do culto também: "Põe os avisos depois da segunda música."\n\n'
        'Quem não é da equipe — alguém de outro ministério que vai dirigir o '
        'culto ou cuidar do data show, ou um convidado de outra igreja — ele '
        'pergunta antes e, com a sua confirmação, cadastra como **de fora da '
        'equipe**, sem conta no app. Música que ainda não está no repertório '
        'ele também cadastra, depois da sua confirmação. Se algo sair errado, '
        'peça para ele apagar o rascunho e refazer.',
  ),
  FaqEntry(
    question: 'Alguém esqueceu a senha. Como ajudo?',
    answer: 'Na aba **Equipe**, abra o menu da pessoa e toque em **Redefinir '
        'senha**. O Pauta mostra uma senha temporária uma única vez, com '
        'botões para copiar e mandar pelo WhatsApp.\n\n'
        'Ao entrar com ela, a pessoa escolhe uma senha nova. A opção só '
        'aparece para quem já tem conta. Quem tem acesso ao próprio e-mail '
        'também pode recuperar sozinho, em **Esqueci minha senha**.',
  ),
];
