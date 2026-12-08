import '../../events/domain/event_datetime.dart';
import '../../event_reviews/domain/event_review.dart';
import '../../events/domain/event_models.dart';
import '../../unavailability/domain/unavailability_models.dart';

/// Quantas músicas a escala tem, ou `null` quando o app **não sabe**.
///
/// A listagem da agenda devolve `songs` vazio de propósito (carregar o
/// repertório de cada escala multiplicaria a resposta), e o que ela traz é o
/// `songCount` de cada culto. Cache gravado antes desse campo existir o traz
/// nulo — e ali "não sei" e "não tem" teriam a mesma cara.
///
/// **Sem saber, cala**: é a mesma regra de `Event.servicesWithoutSongs`. Zero é
/// uma resposta ("nenhuma música ainda"); nulo não é.
int? scheduleSongCount(Event event) {
  if (event.songs.isNotEmpty) return event.songs.length;

  var total = 0;
  for (final service in event.displayServices) {
    final count = service.songCount;
    if (count == null) return null;
    total += count;
  }
  return total;
}

/// Quantos dias faltam para a escala, contados em **dias civis** no fuso da
/// equipe.
///
/// Zero é hoje, um é amanhã. Pelo relógio a conta erraria o caso que mais
/// importa: um culto às 09:00 de amanhã está a menos de 24 horas de uma consulta
/// feita hoje às 20:00, e "faltam 0 dias" viraria "é hoje".
int daysUntilEvent(Event event, DateTime now) {
  final timezone =
      event.timezone.isEmpty ? 'America/Sao_Paulo' : event.timezone;
  final scheduleDay = eventLocalTime(event.startsAt, timezone);
  final today = eventLocalTime(now.toUtc(), timezone);
  return DateTime(scheduleDay.year, scheduleDay.month, scheduleDay.day)
      .difference(DateTime(today.year, today.month, today.day))
      .inDays;
}

/// O que um aviso da Home está dizendo.
///
/// O enum carrega o **fato**, não a frase: quem escreve o texto é a tela, que é
/// onde já vivem os formatadores de horário. Aqui fica só a decisão de qual
/// aviso nasce, que é o que vale a pena travar em teste.
enum HomeNoticeKind {
  /// (liderança) alguém escalado avisou que não pode naquele dia.
  ///
  /// **O primeiro da lista**: é o problema mais caro do domingo, e antes ele
  /// só aparecia dentro da escala — na Web, que não recebe push, o líder
  /// descobria no próprio domingo.
  unavailableAssigned,

  /// (liderança) alguém respondeu "não posso" a uma escala publicada.
  presenceDeclined,

  /// (liderança) a próxima escala da equipe ainda não tem ninguém escalado.
  unstaffedSchedule,

  /// (liderança) escala publicada desta semana com culto ainda sem músicas.
  ///
  /// Logo depois do conflito: a equipe já recebeu a escala e está esperando o
  /// repertório para ouvir e ensaiar. Só repertório planejado -- o "definido
  /// na hora" não tem o que cobrar.
  setlistMissing,

  /// (liderança) escala que já passou e espera a minha avaliação. Por último:
  /// é o único aviso que não atrasa ninguém. Vem da rota de pendências, e não
  /// da lista de escalas (12/2026).
  reviewPending,
}

/// Quantos dias à frente o aviso de músicas em aberto olha: a semana, que é
/// quando a falta já atrasa o ensaio de alguém.
const setlistMissingWindowDays = 7;

/// Um aviso curto da Home, logo abaixo da manchete.
///
/// **Nada aqui é dado novo.** Todo aviso sai da mesma lista de escalas que a
/// tela já mostrou acima — é a leitura dela, não uma segunda requisição.
class HomeNotice {
  const HomeNotice({
    required this.kind,
    this.event,
    this.count = 0,
    this.person,
    this.review,
    this.timezone,
  });

  /// A escala por avaliar, no aviso de [HomeNoticeKind.reviewPending].
  final PendingReview? review;

  /// O fuso da equipe, quando o aviso não traz a escala inteira.
  final String? timezone;

  final HomeNoticeKind kind;

  /// Quem avisou que não pode, no aviso de [HomeNoticeKind.unavailableAssigned].
  final UnavailableMember? person;

  /// A escala de que o aviso fala, quando ele fala de uma.
  final Event? event;

  /// Quantas escalas o aviso conta, quando ele conta.
  final int count;

  /// Para onde o toque leva. Sempre uma rota que já existe.
  String get route => switch (kind) {
        // Direto na escalação, com a pessoa destacada e "Tirar de todas as
        // funções" à mão — o caminho de oito passos virou um.
        HomeNoticeKind.unavailableAssigned =>
          '/agenda/${event!.id}/escalar?substituir=${person!.membershipId}',
        // A escala, e não a escalação: é nela que estão "Substituir" e, se
        // alguém se ofereceu, "Aprovar".
        HomeNoticeKind.presenceDeclined => '/agenda/${event!.id}',
        HomeNoticeKind.unstaffedSchedule => '/agenda/${event!.id}/escalar',
        HomeNoticeKind.setlistMissing => '/agenda/${event!.id}/repertorio',
        HomeNoticeKind.reviewPending => '/agenda/${review!.eventId}/avaliacao',
      };
}

/// A Home, lida a partir da agenda.
///
/// **Uma lista de escalas, quatro respostas.** A Home não busca nada que a
/// agenda já não busque: ela observa o mesmo `eventsProvider((teamId,
/// 'upcoming'))` — mesma chave, mesma resposta, nenhuma requisição a mais — e
/// derreteria em duplicação se cada bloco da tela fizesse a sua própria conta
/// em cima da lista. Aqui a conta é uma só, e é testável sem widget nenhum.
///
/// A diferença que dá razão à tela está em [myNext]: a agenda destaca a próxima
/// escala **da equipe**, e a Home destaca a próxima escala **em que você
/// entra**. Quase sempre são a mesma; quando não são, é justamente aí que a
/// pergunta "quando eu toco?" precisava de resposta.
class HomeSummary {
  const HomeSummary({
    required this.myNext,
    required this.myNextDaysAway,
    required this.myPositions,
    this.myNextNeedsAnswer = false,
    required this.myFollowing,
    required this.notices,
    required this.hasSchedules,
    this.mySameDay = const [],
    this.myMonthCount = 0,
    this.myPendingAnswers = 0,
    this.myUpcoming = const [],
    this.draftCount = 0,
  });

  /// Quantas escalas minhas há no mês civil de hoje, a manchete incluída. É a
  /// linha do atalho "Minhas escalas" ("3 em dezembro").
  final int myMonthCount;

  /// Quantas escalas minhas ainda esperam "Confirmo" ou "Surgiu um imprevisto".
  /// É o selo do atalho: o número que pede ação.
  final int myPendingAnswers;

  /// As próximas escalas em que eu entro, a manchete incluída. É a folha do
  /// atalho "Minhas escalas".
  final List<Event> myUpcoming;

  /// (liderança) Escalas em rascunho. Têm atalho próprio na Home, e por isso
  /// não entram em [notices].
  final int draftCount;

  /// As **outras** escalas suas no mesmo dia de [myNext], com o que você faz
  /// em cada uma. Na equipe que escala por culto, quem toca às 8h e às 18h
  /// está em duas escalas do domingo: a manchete é a das 8h, e a das 18h
  /// entra nela ("Também neste dia: Culto das 18h · Vocal"), em vez de virar
  /// o "E depois" de um domingo que é o mesmo.
  final List<({Event event, List<String> roles})> mySameDay;

  /// A próxima escala em que a pessoa está escalada, dentro do horizonte que a
  /// agenda carregou. Nula quando ela não aparece em nenhuma.
  final Event? myNext;

  /// Quantos dias civis faltam para [myNext]: 0 é hoje, 1 é amanhã. Nulo sem
  /// [myNext].
  ///
  /// **"É hoje" mora na manchete, e não num aviso.** O aviso "Sua escala é
  /// hoje" falava exatamente da escala que a manchete já mostrava — e, com o
  /// limite de dois avisos, tomava a vaga de "Ninguém escalado ainda" de quem
  /// lidera e toca no mesmo domingo.
  final int? myNextDaysAway;

  /// O que ela faz em [myNext] — "Ministra" primeiro, depois as funções (ver
  /// `Event.personalRolesFor`). Vazio quando não há [myNext].
  final List<String> myPositions;

  /// A minha próxima escala ainda espera o meu "confirmo" ou "não posso".
  final bool myNextNeedsAnswer;

  /// A escala seguinte a [myNext] -- **também sua**.
  ///
  /// Responde "e depois?" no fio que a manchete abriu. A pergunta é "quando eu
  /// toco de novo?", e não "o que a equipe faz depois": a segunda é a agenda
  /// que responde, e responder as duas aqui era ter a agenda em miniatura
  /// dentro da Home -- três linhas repetindo a aba do lado.
  final Event? myFollowing;

  /// (liderança) O que pede providência, na ordem de urgência. Todos, e não
  /// só os primeiros: a Home mostra o primeiro no atalho "Avisos" e o número
  /// total no selo; tocar abre a lista inteira.
  final List<HomeNotice> notices;

  /// A equipe tem alguma escala à frente. Separa "você está livre" de "não há
  /// nada marcado" — duas situações que pedem frases diferentes.
  final bool hasSchedules;

  static HomeSummary of(
    List<Event> events, {
    required String membershipId,
    required bool canManage,
    required DateTime now,
    Set<String> pendingAttendance = const {},
  }) {
    // A lista já vem ordenada do servidor (a mais próxima primeiro) e é essa
    // ordem que faz "a primeira em que eu entro" ser "a próxima em que eu
    // entro". Reordenar aqui só criaria uma segunda verdade.
    final minhas = [
      for (final event in events)
        if (event.positionsForMembership(membershipId).isNotEmpty) event,
    ];
    final myNext = minhas.firstOrNull;
    bool mesmoDia(Event e) =>
        myNext != null &&
        isSameLocalDay(
          e.startsAt,
          myNext.startsAt,
          myNext.timezone.isEmpty ? 'America/Sao_Paulo' : myNext.timezone,
        );
    final doMesmoDia = [
      for (final e in minhas.skip(1))
        if (mesmoDia(e)) (event: e, roles: e.personalRolesFor(membershipId)),
    ];
    final depois = minhas.skip(1).where((e) => !mesmoDia(e)).firstOrNull;
    bool aguardaResposta(Event e) =>
        e.acceptsConfirmation &&
        !pendingAttendance.contains(e.id) &&
        !e.confirmations.containsKey(membershipId);
    bool noMesmoMes(Event e) {
      final tz = e.timezone.isEmpty ? 'America/Sao_Paulo' : e.timezone;
      final dia = eventLocalTime(e.startsAt, tz);
      final hoje = eventLocalTime(now.toUtc(), tz);
      return dia.year == hoje.year && dia.month == hoje.month;
    }

    return HomeSummary(
      myNext: myNext,
      myNextDaysAway: myNext == null ? null : daysUntilEvent(myNext, now),
      myPositions: myNext?.personalRolesFor(membershipId) ?? const [],
      myNextNeedsAnswer: myNext != null && aguardaResposta(myNext),
      myMonthCount: minhas.where(noMesmoMes).length,
      myPendingAnswers: minhas.where(aguardaResposta).length,
      myUpcoming: minhas,
      draftCount: canManage ? events.where((e) => e.isDraft).length : 0,
      // A segunda em que eu entro, e não a segunda da equipe: a manchete abriu
      // o fio de "quando eu toco", e "e depois?" continua o mesmo fio.
      myFollowing: depois,
      mySameDay: doMesmoDia,
      hasSchedules: events.isNotEmpty,
      notices: _notices(
        events,
        canManage: canManage,
        now: now,
        headlineId: myNext?.id,
        pendingAttendance: pendingAttendance,
      ),
    );
  }

  static List<HomeNotice> _notices(
    List<Event> events, {
    required bool canManage,
    required DateTime now,
    String? headlineId,
    required Set<String> pendingAttendance,
  }) {
    final notices = <HomeNotice>[];

    if (canManage) {
      // O conflito vem antes de tudo. A listagem só traz esse aviso para quem
      // lidera (`warnings.unavailableAssigned`), e a primeira escala com ele é
      // a mais urgente — a lista já vem em ordem de data.
      final conflito = events
          .where((e) => e.warnings.unavailableAssigned.isNotEmpty)
          .firstOrNull;
      if (conflito != null) {
        notices.add(
          HomeNotice(
            kind: HomeNoticeKind.unavailableAssigned,
            event: conflito,
            person: conflito.warnings.unavailableAssigned.first,
            count: conflito.warnings.unavailableAssigned.length,
          ),
        );
      }

      // Recusa em escala publicada, se não for a mesma do aviso acima.
      final recusa = events
          .where(
            (e) =>
                e.id != conflito?.id &&
                !pendingAttendance.contains(e.id) &&
                (e.presenceCounts?.declined ?? 0) > 0,
          )
          .firstOrNull;
      if (recusa != null) {
        notices.add(
          HomeNotice(
            kind: HomeNoticeKind.presenceDeclined,
            event: recusa,
            count: recusa.presenceCounts!.declined,
          ),
        );
      }

      // A escala da manchete já diz "Músicas a definir" ali mesmo: o mesmo
      // compromisso em dois blocos vizinhos é o que a Home evita.
      final semMusica = events
          .where(
            (e) =>
                e.id != headlineId &&
                !e.isDraft &&
                e.servicesWithoutSongs.isNotEmpty &&
                daysUntilEvent(e, now) >= 0 &&
                daysUntilEvent(e, now) < setlistMissingWindowDays,
          )
          .firstOrNull;
      if (semMusica != null) {
        notices.add(
          HomeNotice(kind: HomeNoticeKind.setlistMissing, event: semMusica),
        );
      }

      final unstaffed = events.where((e) => e.assignments.isEmpty).firstOrNull;
      if (unstaffed != null) {
        notices.add(
          HomeNotice(
            kind: HomeNoticeKind.unstaffedSchedule,
            event: unstaffed,
          ),
        );
      }
    }

    return notices;
  }
}
