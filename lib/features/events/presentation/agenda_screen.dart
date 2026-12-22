import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../onboarding/domain/member_tour.dart';
import '../../onboarding/presentation/tour_target.dart';
import '../../../core/date/civil_date.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/responsive/adaptive_dialog.dart';
import '../../../core/responsive/app_breakpoints.dart';
import '../../../core/storage/read_cache.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_button_styles.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_choice_bar.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_skeleton.dart';
import '../../../shared/widgets/cache_stamp_banner.dart';
import '../../../shared/widgets/greeting_header.dart';
import '../../../shared/widgets/section_header.dart';
import '../../auth/application/auth_controller.dart';
import '../../team/data/team_repository.dart';
import '../../team/domain/service_template.dart';
import '../../team/presentation/team_onboarding.dart';
import '../../team_events/data/team_event_repository.dart';
import '../../team_events/domain/team_event.dart';
import '../../team_events/presentation/team_event_tile.dart';
import '../../update/presentation/app_update_banner.dart';
import '../data/agenda_provider.dart';
import '../data/event_repository.dart';
import '../domain/agenda_entry.dart';
import '../domain/event_datetime.dart';
import '../domain/event_models.dart';
import '../domain/open_date.dart';
import 'agenda_calendar.dart';
import 'agenda_event_tile.dart';
import 'agenda_open_dates.dart';

final agendaNowProvider = Provider<DateTime>((ref) => DateTime.now());

/// O mês da equipe, com a lista do dia embaixo.
///
/// **A linha é a mesma da Home** ([CompactScheduleTile]): mesmo bloco de data,
/// mesmos horários, mesma pílula "VOCÊ", mesmas linhas de estado. A agenda
/// chegou a ter um cartão próprio por horário, e o efeito foi o de sempre —
/// duas telas do mesmo app parecendo de apps diferentes, e duas listas de
/// escala divergindo no primeiro ajuste. O que a agenda tem de seu é o
/// **calendário**; a escala, quando aparece escrita, se escreve de um jeito só.
///
/// **A agenda é sempre a da equipe, e o que é seu vem em lima**: o dia no
/// calendário, o bloco da data e a pílula "VOCÊ" da linha. "Em que domingos eu
/// toco?" se responde no mês sem esconder o resto da equipe — até 12/2026 era
/// um recorte "Minhas escalas", que trocava uma pergunta pela outra. Quem
/// lidera ainda tem o recorte "Rascunhos" ([AgendaFilter]).
///
/// **Escalas e eventos convivem na mesma lista.** O evento da equipe (reunião,
/// churrasco) não é escala e tem entidade própria, mas para quem consulta o
/// mês é a mesma pergunta: "o que tem neste dia?". Por isso a lista se chama
/// "Próximos compromissos" e não "Próximas escalas" — prometer só escala
/// faria a reunião de quinta parecer uma delas.
class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key, this.initialFilter});

  /// O recorte pedido pela rota (`/agenda?filtro=rascunhos`, vindo do atalho
  /// da Home). Nulo: o de sempre.
  final AgendaFilter? initialFilter;

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  DateTime? _selected;
  DateTime? _month;
  String? _teamKey;
  int _upcomingCount = 6;
  late AgendaFilter _filter = widget.initialFilter ?? AgendaFilter.all;

  @override
  void didUpdateWidget(covariant AgendaScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A agenda pode já estar montada quando o aviso da Home a abre com outro
    // recorte: a rota muda, a tela continua.
    if (widget.initialFilter != null &&
        widget.initialFilter != oldWidget.initialFilter) {
      _filter = widget.initialFilter!;
      _upcomingCount = 6;
    }
  }

  /// As datas sem escala abertas embaixo do resumo. Começam recolhidas: são
  /// planejamento, e a lista inteira empurrava "Próximos compromissos" para
  /// longe.

  /// No celular, o calendário pode mostrar só a semana. O mês inteiro ocupa
  /// quase uma tela, e a primeira escala da lista aparecia depois de uma tela
  /// e meia.
  bool _calendarCollapsed = false;

  /// Trocar de mês **não escolhe o dia 1**. "Quinta-feira, 1 de outubro — Nada
  /// marcado" aparecia sem ninguém ter pedido. O mês novo abre no primeiro dia
  /// com compromisso (ou em hoje, no mês atual); sem compromisso nenhum,
  /// nenhum dia fica escolhido e a lista do dia some.
  void _changeMonth(
    DateTime month, {
    required DateTime today,
    required Map<String, int> markedDays,
  }) {
    final mes = DateTime(month.year, month.month);
    DateTime? dia;
    if (mes.year == today.year && mes.month == today.month) {
      dia = today;
    } else {
      final ultimo = DateTime(mes.year, mes.month + 1, 0).day;
      for (var d = 1; d <= ultimo; d++) {
        final candidato = DateTime(mes.year, mes.month, d);
        if ((markedDays[dateKey(candidato)] ?? 0) > 0) {
          dia = candidato;
          break;
        }
      }
    }
    setState(() {
      _month = mes;
      _selected = dia;
      _monthWithoutDay = dia == null;
      _pendingAutoSelectMonth = dia == null ? mes : null;
      _upcomingCount = 6;
    });
  }

  /// O mês foi trocado e não havia dia com compromisso: nada escolhido.
  bool _monthWithoutDay = false;

  /// Mês recém-aberto esperando o carregamento do recorte mensal para escolher
  /// o primeiro dia com compromisso (ou ficar vazio se o mês não tiver nada).
  DateTime? _pendingAutoSelectMonth;

  void _select(DateTime day) => setState(() {
        _selected = day;
        _monthWithoutDay = false;
        _pendingAutoSelectMonth = null;
        _month = DateTime(day.year, day.month);
        _upcomingCount = 6;
      });

  /// Trocar o recorte devolve a lista ao tamanho inicial: ter tocado em "ver
  /// mais" na agenda inteira não é um pedido para ver trinta e seis
  /// rascunhos.
  void _changeFilter(AgendaFilter filter) => setState(() {
        _filter = filter;
        _upcomingCount = 6;
      });

  bool _publishingDrafts = false;

  /// "Publicar os 4 rascunhos de janeiro": quem monta o mês de uma vez (o
  /// copiloto, "Copiar de") publicava escala por escala. Uma por vez, como o
  /// botão da escala faz, para cada uma passar pela mesma conferência; a que
  /// a API recusa (sem ninguém escalado) fica como rascunho e é dita no fim.
  Future<void> _publishDrafts(
    String teamId,
    DateTime month,
    List<Event> drafts,
  ) async {
    final name = DateFormat('MMMM', 'pt_BR').format(month);
    final confirmed = await showConfirmDialog(
      context,
      title: 'Publicar ${drafts.length} rascunhos de $name?',
      message: 'A equipe passa a ver estas escalas, e cada pessoa recebe um '
          'aviso por escala em que está.',
      confirmLabel: 'Publicar ${drafts.length} escalas',
    );
    if (!confirmed || !mounted) return;
    setState(() => _publishingDrafts = true);
    final repository = ref.read(eventRepositoryProvider);
    final skipped = <String>[];
    for (final event in drafts) {
      try {
        await repository.publish(event.id);
      } on ApiException {
        skipped.add(formatEventDayMonth(event.startsAt, event.timezone));
      }
    }
    invalidateAgendaSchedules(ref, teamId);
    if (!mounted) return;
    setState(() => _publishingDrafts = false);
    final published = drafts.length - skipped.length;
    showAppSnackBar(
      context,
      skipped.isEmpty
          ? '$published escalas publicadas para a equipe.'
          : '$published publicadas. Continua${skipped.length == 1 ? '' : 'm'} '
              'como rascunho, sem ninguém escalado: ${skipped.join(', ')}.',
      tone: skipped.isEmpty ? AppTone.success : AppTone.warning,
    );
  }

  Future<void> _refresh(String teamId, DateTime month) async {
    ref.invalidate(agendaNowProvider);
    invalidateAgendaSchedules(ref, teamId);
    invalidateTeamEventLists(ref, teamId);
    // Os erros são exibidos pela tela, inclusive durante atualização manual.
    await Future.wait([
      ref.read(eventsProvider((teamId, 'upcoming')).future).then<void>(
            (_) {},
            onError: (Object _, StackTrace stack) {},
          ),
      ref.read(agendaMonthProvider((teamId, month)).future).then<void>(
            (_) {},
            onError: (Object _, StackTrace stack) {},
          ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final teamId = ref.watch(activeTeamIdProvider);
    if (auth.teams.isEmpty || teamId == null) return const TeamOnboarding();
    final team = auth.teams.where((t) => t.teamId == teamId).firstOrNull ??
        auth.teams.first;
    // No máximo duas consultas de escalas: `upcoming` (compartilhada com a
    // Home, para "Próximos compromissos" e datas em aberto) e o recorte do mês
    // exibido no calendário (que cobre inclusive meses passados e futuros).
    final upcoming = ref.watch(eventsProvider((teamId, 'upcoming')));
    final upcomingEvents = upcoming.valueOrNull?.data ?? const <Event>[];
    final teamTimezone = ref.watch(teamProvider(teamId)).valueOrNull?.timezone;
    final timezone = teamTimezone ??
        upcomingEvents
            .where((e) => e.timezone.isNotEmpty)
            .firstOrNull
            ?.timezone ??
        'America/Sao_Paulo';
    final now = ref.watch(agendaNowProvider);
    final localNow = eventLocalTime(now, timezone);
    final today = DateTime(localNow.year, localNow.month, localNow.day);
    if (_teamKey != '$teamId/$timezone') {
      _teamKey = '$teamId/$timezone';
      _selected = today;
      _monthWithoutDay = false;
      _pendingAutoSelectMonth = null;
      _month = agendaMonthInTimezone(now, timezone);
      _upcomingCount = 6;
    }
    // Sem dia escolhido (mês trocado sem compromisso), as contas usam hoje,
    // mas a lista do dia não aparece.
    final hasDay = !_monthWithoutDay;
    final selected = _selected ?? today;
    final month = _month!;
    final monthAsync = ref.watch(agendaMonthProvider((teamId, month)));
    final monthEvents = monthAsync.valueOrNull?.data ?? const <Event>[];
    // Os rascunhos que ainda vão acontecer: os de dias passados ficam de fora
    // de "publicar todos", que avisaria a equipe de um culto que já foi.
    final monthDrafts = [
      for (final event in monthEvents)
        if (event.isDraft && !event.startsAt.isBefore(today)) event,
    ];
    final seenIds = <String>{};
    final events = <Event>[
      for (final event in monthEvents)
        if (seenIds.add(event.id)) event,
      for (final event in upcomingEvents)
        if (seenIds.add(event.id)) event,
    ];
    // Os eventos da equipe entram na mesma agenda, e não numa aba própria:
    // quem abre esta tela quer o mês inteiro, e "reunião de quinta" some se
    // estiver atrás de outro toque. Falham em silêncio de propósito — um
    // churrasco que não carregou não pode esconder o domingo.
    final teamEvents = [
      ...ref
              .watch(teamEventsProvider((teamId, 'upcoming')))
              .valueOrNull
              ?.data ??
          <TeamEvent>[],
      ...ref
              .watch(teamEventsMonthProvider((teamId, month)))
              .valueOrNull
              ?.data ??
          <TeamEvent>[],
    ];

    // A agenda inteira **e** o recorte escolhido. As duas listas existem por
    // causa do dia vazio em "Rascunhos": ele precisa saber a diferença entre
    // "nada neste dia" e "o que há já foi publicado".
    final allEntries = agendaEntries(events, teamEvents: teamEvents);
    final entries = filterAgendaEntries(allEntries, filter: _filter);
    final mineDays =
        myScheduleDays(allEntries, membershipId: team.membershipId);
    final groups = groupAgendaRows(entries);
    // **Linhas, e não horários**: o calendário conta compromissos como a lista
    // os conta. Um domingo com culto de manhã e de noite é *uma* escala, e
    // marcar dois traços ali faria a equipe achar que toca em dobro -- a mesma
    // razão pela qual `groupAgendaRows` existe.
    final markedDays = {
      for (final entry in groups.entries) entry.key: entry.value.length,
    };
    if (_pendingAutoSelectMonth == month && monthAsync.hasValue) {
      final firstDay = _firstMarkedDayInMonth(month, markedDays);
      _pendingAutoSelectMonth = null;
      if (firstDay != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _month != month || !_monthWithoutDay) return;
          setState(() {
            _selected = firstDay;
            _monthWithoutDay = false;
          });
        });
      }
    }
    final selectedRows = hasDay
        ? groups[dateKey(selected)] ?? const <AgendaEntry>[]
        : const <AgendaEntry>[];
    final dayHasAny = (groupAgendaRows(allEntries)[dateKey(selected)] ??
            const <AgendaEntry>[])
        .isNotEmpty;
    final selectedIds = {for (final row in selectedRows) row.rowId};

    // As próximas, sem repetir o que já está na lista do dia. A ordem é a das
    // entradas, que vêm ordenadas pelo horário — escalas e eventos misturados,
    // porque é assim que o mês acontece.
    final nextRows = <AgendaEntry>[];
    for (final entry in entries) {
      if (entry.day.isBefore(today) || selectedIds.contains(entry.rowId)) {
        continue;
      }
      if (!nextRows.any((row) => row.rowId == entry.rowId)) {
        nextRows.add(entry);
      }
    }

    // O dia selecionado pertence ao mês exibido; para dias de hoje em diante,
    // se o recorte do mês falhar offline mas `upcoming` estiver em cache, ainda
    // dá para exibir o que `upcoming` conhece.
    final daySource = monthAsync.hasValue || selected.isBefore(today)
        ? monthAsync
        : (upcoming.hasValue ? upcoming : monthAsync);
    final dayIncomplete = monthAsync.hasValue
        ? _outsideRangeCoverage(monthAsync.valueOrNull, selected)
        : (!selected.isBefore(today) &&
            _outsideUpcomingCoverage(upcoming.valueOrNull, selected));
    final monthIncomplete = !monthAsync.hasValue ||
        (monthAsync.valueOrNull!.data.length >= agendaQueryLimit);
    final monthLoaded = monthAsync.hasValue;
    final monthHasEntries = entries.any(
      (entry) => entry.day.year == month.year && entry.day.month == month.month,
    );

    // A grade de cultos só interessa a quem monta escala.
    final planning = team.canManage;
    final templates = planning
        ? ref.watch(serviceTemplatesProvider(teamId)).valueOrNull
        : null;
    final planningDates = templates != null && upcoming.hasValue
        ? openDates(
            templates: templates,
            events: upcoming.valueOrNull!.data,
            timezone: timezone,
            now: localNow,
            perService: team.schedulesPerService,
          )
        : const <OpenDate>[];
    final cacheDates = [
      for (final source in [upcoming, monthAsync])
        if (source.valueOrNull case final value?)
          if (value.fromCache && value.cachedAt != null) value.cachedAt!,
    ]..sort();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    void createSchedule() =>
        context.push('/agenda/novo?data=${dateKey(selected)}');

    // **O "+" leva a próxima data da grade quando o dia escolhido não tem
    // culto.** Com hoje (uma terça) selecionado, "Nova escala" abria numa
    // terça "sem grade" e sem culto nenhum, e a primeira coisa a fazer era
    // trocar a data. A linha do dia vazio continua indo para o próprio dia:
    // ali a pessoa escolheu o dia de propósito.
    final gradeDaEquipe = team.canManage
        ? ref.watch(serviceTemplatesProvider(teamId)).valueOrNull
        : null;
    final scheduleDay = _scheduleDayFor(
      selected.isBefore(today) ? today : selected,
      gradeDaEquipe,
    );
    // O Copiloto de Escalas entra no mesmo menu, para a liderança de toda
    // equipe (12/2026: é conta, não IA, e saiu do interruptor do Pauta
    // Admin). O mês é o que o calendário mostra (nunca um que já passou).
    final copilot = team.canManage;
    final thisMonth = DateTime(today.year, today.month);
    final visibleMonth = _month ?? thisMonth;
    final copilotMonth =
        visibleMonth.isBefore(thisMonth) ? thisMonth : visibleMonth;
    void create() => _openCreateMenu(
          context,
          selected,
          today,
          scheduleDay: scheduleDay,
          copilotMonth: copilot ? copilotMonth : null,
        );

    // Largura da **janela**, e não a da lista: onde o botão de criar mora é
    // decisão sobre o formato da tela (polegar × mouse), e é a mesma decisão
    // que a Home toma — ver o botão mudar de forma ao trocar de aba é o que
    // faz duas telas parecerem de dois apps.
    final janelaLarga = AppBreakpoints.of(context).isWide;
    final fab = team.canManage && !janelaLarga;

    final calendar = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TourTarget(
          id: TourTargetIds.agendaCalendar,
          child: Builder(
            builder: (context) {
              // Recolher só faz sentido no celular, onde o calendário empurra
              // a lista. Com a barra lateral ele fica ao lado dela, e cabe.
              final narrow = !AppBreakpoints.of(context).isWide;
              return AgendaCalendar(
                month: month,
                selectedDay: hasDay ? selected : null,
                today: today,
                markedDays: markedDays,
                mineDays: mineDays,
                onSelected: _select,
                onMonthChanged: (m) => _changeMonth(
                  m,
                  today: today,
                  markedDays: markedDays,
                ),
                onToday: () => _select(today),
                legend: switch (_filter) {
                  AgendaFilter.drafts => 'Com rascunho',
                  AgendaFilter.all => 'Com compromisso',
                },
                collapsed: narrow && _calendarCollapsed,
                onToggleCollapsed: narrow
                    ? () => setState(
                          () => _calendarCollapsed = !_calendarCollapsed,
                        )
                    : null,
              );
            },
          ),
        ),
        if (_filter.isDrafts && team.canManage && monthDrafts.length > 1)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: AppButtonStyles.compactText,
              onPressed: _publishingDrafts
                  ? null
                  : () => _publishDrafts(teamId, month, monthDrafts),
              icon: const Icon(AppIcons.paperPlaneRight, size: 18),
              label: Text(
                _publishingDrafts
                    ? 'Publicando…'
                    : 'Publicar os ${monthDrafts.length} rascunhos de '
                        '${DateFormat('MMMM', 'pt_BR').format(month)}',
              ),
            ),
          ),
        // Mês que a consulta não cobre inteiro fica calado: dizer "pode ter
        // escalas fora do período disponível" era expor o limite da API a
        // quem só queria ver o mês. O vazio só é afirmado quando é verdade.
        if (!monthIncomplete && monthLoaded && !monthHasEntries)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Text(
              _filter.isDrafts
                  ? 'Nenhum rascunho neste mês.'
                  : 'Nenhuma escala neste mês.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
      ],
    );

    Widget daySection({required bool wide}) {
      if (daySource.isLoading && !daySource.hasValue) {
        return const _AgendaLoading();
      }
      if (daySource.hasError && !daySource.hasValue) {
        return _AgendaError(
          error: daySource.error!,
          onRetry: () => _refresh(teamId, month),
        );
      }
      return AppGroup(
        title: _dayLabel(selected, today),
        // Sem ação própria: criar evento saiu daqui e entrou no menu do botão
        // **Nova**, junto de criar escala. Eram dois pontos de partida para a
        // mesma intenção ("quero marcar alguma coisa"), em dois cantos da
        // tela e com dois pesos visuais -- e quem não conhece o vocabulário do
        // app precisava saber de antemão que "escala" e "evento" são coisas
        // diferentes para escolher por qual dos dois começar.
        dividerIndent: AppGroup.textIndent,
        children: selectedRows.isEmpty
            ? [
                _emptyDayRow(
                  dayIncomplete: dayIncomplete,
                  dayHasAny: dayHasAny,
                  canManage: team.canManage,
                  // Direto na escala, e não no menu: a linha já **diz** o que
                  // vai acontecer ("Criar escala"). Perguntar de novo logo
                  // depois seria um passo a mais para chegar no mesmo lugar.
                  onCreate: createSchedule,
                  drafts: _filter.isDrafts,
                ),
              ]
            : [
                for (final row in selectedRows)
                  _agendaRow(
                    row,
                    prefixo: 'selected',
                    canManage: team.canManage,
                    membershipId: team.membershipId,
                    wide: wide,
                  ),
              ],
      );
    }

    // O mês da primeira data sem escala: é o que o "montar de uma vez"
    // oferece, direto na proposta (`gerar=1`), sem o passo de configurar.
    final openMonth = planningDates.isEmpty
        ? null
        : planningDates
            .map((d) => d.dateParam.substring(0, 7))
            .reduce((a, b) => a.compareTo(b) <= 0 ? a : b);
    final openMonthName = openMonth == null
        ? null
        : DateFormat('MMMM', 'pt_BR').format(
            DateTime(
              int.parse(openMonth.substring(0, 4)),
              int.parse(openMonth.substring(5, 7)),
            ),
          );

    // Por culto, cada linha é um culto, e não um dia.
    final openDatesTitle = team.schedulesPerService
        ? (planningDates.length == 1
            ? '1 culto sem escala'
            : '${planningDates.length} cultos sem escala')
        : (planningDates.length == 1
            ? '1 data sem escala'
            : '${planningDates.length} datas sem escala');

    // Planejamento (datas da grade sem escala) e a lista de próximos
    // compromissos, como blocos: no celular vêm um embaixo do outro; no
    // monitor cada um vai para a sua coluna.
    List<Widget> planningBlock({required bool wide}) => [
        // **Planejamento perto do topo.** As datas da grade sem escala
        // pedem providência de quem lidera: uma linha que conta e abre a
        // lista numa folha, ao lado do copiloto que monta o mês.
        if (planningDates.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          AppGroup(
            children: [
              AppGroupRow(
                icon: AppIcons.repeat,
                title: openDatesTitle,
                onTap: () => showOpenDatesSheet(
                  context,
                  teamId: teamId,
                  title: openDatesTitle,
                  dates: planningDates,
                  wide: wide,
                ),
              ),
              if (openMonth != null)
                AppGroupRow(
                  icon: AppIcons.sparkle,
                  title: 'Montar $openMonthName com o copiloto',
                  onTap: () => context.push(
                    '/agenda/copiloto?mes=$openMonth&gerar=1',
                  ),
                ),
            ],
          ),
        ],
        ];

    List<Widget> upcomingBlock({required bool wide}) => [
        if (monthAsync.hasError &&
            !monthAsync.hasValue &&
            (!hasDay || daySource != monthAsync)) ...[
          _AgendaError(
            error: monthAsync.error!,
            message:
                'Não foi possível carregar as escalas deste mês.',
            onRetry: () => _refresh(teamId, month),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (upcoming.isLoading && !upcoming.hasValue)
          const _AgendaLoading()
        else if (upcoming.hasError && !upcoming.hasValue)
          _AgendaError(
            error: upcoming.error!,
            onRetry: () => _refresh(teamId, month),
          )
        else
          // O mesmo bloco da Home, com a mesma linha de escala. O
          // título diz "compromissos" e não "escalas" porque aqui
          // a lista tem as duas coisas -- e prometer só escala
          // faria a reunião de quinta parecer uma delas.
          AppGroup(
            title: 'Próximos compromissos',
            dividerIndent: AppGroup.textIndent,
            children: [
              if (nextRows.isEmpty)
                AppGroupRow(
                  title: _filter.isDrafts
                      ? 'Nenhum rascunho por perto.'
                      : 'Nada mais marcado por perto.',
                  showChevron: false,
                )
              else ...[
                for (final row
                    in nextRows.take(_upcomingCount))
                  _agendaRow(
                    row,
                    prefixo: 'upcoming',
                    canManage: team.canManage,
                    membershipId: team.membershipId,
                    wide: wide,
                  ),
                if (nextRows.length > _upcomingCount)
                  AppGroupRow(
                    icon: AppIcons.caretDown,
                    title: 'Ver mais',
                    showChevron: false,
                    onTap: () =>
                        setState(() => _upcomingCount += 6),
                  ),
              ],
            ],
          ),
        ];

    return Scaffold(
      // No celular, o canto inferior direito é onde o polegar chega. Com
      // mouse ele sobe para o cabeçalho, junto do título da tela. A diferença
      // para a Home é o que o botão leva junto: aqui, o dia selecionado.
      floatingActionButton: fab
          ? TourTarget(
              id: TourTargetIds.agendaNew,
              child: FloatingActionButton.extended(
                onPressed: create,
                icon: const Icon(AppIcons.plus),
                label: const Text('Nova'),
                tooltip: 'Criar escala ou evento',
              ),
            )
          : null,
      body: SafeArea(
        bottom: false,
        child: AppContentWidth.wide(
          child: Column(
            children: [
              // O mesmo cabeçalho da Home ([TabHeader]): muda só o título. Com
              // mouse, atualizar e criar sobem para cá; no celular há o gesto
              // de puxar e o botão flutuante.
              TabHeader(
                title: 'Agenda',
                teamName: team.name,
                activeTeamId: teamId,
                showTeamSwitcher: !janelaLarga,
                teams: [
                  for (final item in auth.teams)
                    (id: item.teamId, name: item.name),
                ],
                onTeamChanged: (id) =>
                    ref.read(activeTeamIdProvider.notifier).select(id),
                trailing: [
                  if (janelaLarga)
                    IconButton(
                      tooltip: 'Atualizar agenda',
                      onPressed: () => _refresh(teamId, month),
                      icon: const Icon(AppIcons.arrowClockwise),
                    ),
                  if (team.canManage && janelaLarga)
                    TourTarget(
                      id: TourTargetIds.agendaNew,
                      child: Tooltip(
                        message: 'Criar escala ou evento',
                        child: FilledButton.icon(
                          onPressed: create,
                          icon: const Icon(AppIcons.plus, size: 18),
                          label: const Text('Nova'),
                          style: AppButtonStyles.compact,
                        ),
                      ),
                    ),
                ],
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => _refresh(teamId, month),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      // A largura de que a **lista** dispõe, e não a da janela: é o
                      // mesmo número com que a Home vira a linha em colunas.
                      final wide = constraints.maxWidth >= 880;

                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.screenPadding,
                          0,
                          AppSpacing.screenPadding,
                          // Espaço para o botão flutuante não cobrir a última linha.
                          // Sem ele (monitor), o rodapé volta ao normal.
                          fab ? AppSpacing.fabClearance : AppSpacing.xxl,
                        ),
                        children: [
                          const AppUpdateBanner(),
                          if (cacheDates.isNotEmpty) ...[
                            CacheStampBanner(cachedAt: cacheDates.first),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          // O recorte fica **acima** do calendário porque manda nele
                          // também: em "Rascunhos" os dias pintados são os que têm
                          // rascunho. Só quem lidera tem recorte; para quem não
                          // lidera a agenda é uma só.
                          if (team.canManage) ...[
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: wide ? 420 : double.infinity,
                              ),
                              child: AppChoiceBar<AgendaFilter>(
                                value: _filter,
                                onChanged: _changeFilter,
                                options: const [
                                  AppChoice(
                                    value: AgendaFilter.all,
                                    label: 'Todas',
                                  ),
                                  AppChoice(
                                    value: AgendaFilter.drafts,
                                    label: 'Rascunhos',
                                    icon: AppIcons.notePencil,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                          // **Lado a lado quando cabe**: o calendário à
                          // esquerda e, à direita, o dia e os próximos
                          // compromissos. Empilhados, a primeira escala da
                          // lista aparecia a 700px do topo num monitor.
                          if (wide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      calendar,
                                      ...planningBlock(wide: false),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xl),
                                Expanded(
                                  flex: 6,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (hasDay) ...[
                                        daySection(wide: false),
                                        const SizedBox(height: AppSpacing.xl),
                                      ],
                                      ...upcomingBlock(wide: false),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            calendar,
                            if (hasDay) ...[
                              const SizedBox(height: AppSpacing.lg),
                              daySection(wide: wide),
                            ],
                            ...planningBlock(wide: wide),
                            const SizedBox(height: AppSpacing.xl),
                            ...upcomingBlock(wide: wide),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// O que se cria pelo botão **Nova**.
enum _NewKind { schedule, event, month }

/// O único ponto de partida da agenda: "quero marcar alguma coisa neste dia".
///
/// Eram dois. O botão flutuante criava escala e um "+ Evento" discreto, dentro
/// do cabeçalho da lista do dia, criava evento -- dois pesos visuais, dois
/// cantos da tela e a exigência de já saber a diferença entre as duas palavras
/// para escolher por onde começar. Agora a diferença é **explicada no momento
/// da escolha**, com uma linha embaixo de cada opção dizendo para que ela
/// serve.
///
/// Folha no celular e diálogo no monitor, pelo [showAdaptiveSheet] que o resto
/// do app já usa: a mesma escolha, no lugar onde a mão (ou o cursor) a espera.
/// Os dois caminhos continuam sendo os de sempre -- este menu só decide para
/// qual deles ir, e leva junto o **dia selecionado**, que é o que o botão da
/// agenda sempre teve de seu.
/// O dia em que a escala nova nasce: o escolhido, se tem culto na grade;
/// senão, o próximo dia da grade a partir dele. Sem grade, o escolhido.
DateTime _scheduleDayFor(DateTime from, List<ServiceTemplate>? templates) {
  final ativos = templates?.where((t) => t.isActive).toList() ?? const [];
  if (ativos.isEmpty) return from;
  for (var offset = 0; offset < 8 * 7; offset++) {
    final dia = DateTime(from.year, from.month, from.day + offset);
    if (ativos.any((t) => t.matchesDate(dia))) return dia;
  }
  return from;
}

Future<void> _openCreateMenu(
  BuildContext context,
  DateTime selected,
  DateTime today, {
  required DateTime scheduleDay,
  DateTime? copilotMonth,
}) async {
  final escalaEmOutroDia = dateKey(scheduleDay) != dateKey(selected);
  final choice = await showAdaptiveSheet<_NewKind>(
    context: context,
    maxWidth: 420,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final scheme = theme.colorScheme;

      return SafeArea(
        // Rolável: com a fonte do sistema aumentada as duas explicações
        // passam de duas linhas cada, e uma folha que não rola engole a
        // segunda opção — que é justamente a que veio ganhar visibilidade.
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.xs,
                  AppSpacing.xl,
                  AppSpacing.md,
                ),
                // A data vem escrita: o botão leva o dia selecionado junto, e
                // quem toca nele depois de navegar pelo mês precisa ver em
                // qual dia a coisa vai nascer -- antes do formulário.
                child: SectionHeader(
                  title: 'Criar',
                  subtitle: _dayLabel(selected, today),
                  padding: EdgeInsets.zero,
                ),
              ),
              _CreateOption(
                icon: AppIcons.usersThree,
                title: 'Nova escala',
                // Quando o dia escolhido não tem culto, a escala vai para o
                // próximo dia da grade — e isso é dito aqui, antes do toque.
                subtitle: escalaEmOutroDia
                    ? 'No próximo dia de culto: '
                        '${_dayLabel(scheduleDay, today)}'
                    : null,
                onTap: () => Navigator.pop(sheetContext, _NewKind.schedule),
              ),
              Divider(
                color: scheme.outlineVariant,
                height: 1,
                indent: AppSpacing.xl,
                endIndent: AppSpacing.xl,
              ),
              _CreateOption(
                icon: AppIcons.calendarBlank,
                title: 'Novo evento',
                onTap: () => Navigator.pop(sheetContext, _NewKind.event),
              ),
              if (copilotMonth != null) ...[
                Divider(
                  color: scheme.outlineVariant,
                  height: 1,
                  indent: AppSpacing.xl,
                  endIndent: AppSpacing.xl,
                ),
                _CreateOption(
                  icon: AppIcons.sparkle,
                  title: 'Montar '
                      '${DateFormat('MMMM', 'pt_BR').format(copilotMonth)} '
                      'com o copiloto',
                  onTap: () => Navigator.pop(sheetContext, _NewKind.month),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      );
    },
  );

  if (choice == null || !context.mounted) return;
  final dia = dateKey(selected);
  switch (choice) {
    case _NewKind.schedule:
      context.push('/agenda/novo?data=${dateKey(scheduleDay)}');
    case _NewKind.event:
      context.push('/eventos/novo?data=$dia');
    case _NewKind.month:
      final m = copilotMonth!;
      context.push(
        '/agenda/copiloto?mes=${m.year}-${m.month.toString().padLeft(2, '0')}',
      );
  }
}

/// Uma opção do menu de criação.
///
/// Linha inteira tocável e com a explicação embaixo do nome: é o mesmo formato
/// de [AppGroupRow], que é como o app escreve "escolha um destes" em toda
/// tela de configuração.
class _CreateOption extends StatelessWidget {
  const _CreateOption({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.xs,
      ),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: Icon(icon, size: 20, color: scheme.onPrimaryContainer),
      ),
      title: Text(title, style: theme.textTheme.titleSmall),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
    );
  }
}

/// Uma linha da agenda, seja ela escala ou evento.
///
/// O `switch` é exaustivo por construção ([AgendaEntry] é `sealed`): quando
/// aparecer uma terceira natureza de compromisso, é o compilador que cobra o
/// desenho dela, e não uma tela mostrando uma linha em branco.
Widget _agendaRow(
  AgendaEntry row, {
  required String prefixo,
  required bool canManage,
  required String membershipId,
  required bool wide,
}) {
  final key = ValueKey('$prefixo-${row.rowId}');
  return switch (row) {
    ScheduleEntry(:final event) => CompactScheduleTile(
        key: key,
        event: event,
        canManage: canManage,
        membershipId: membershipId,
        wide: wide,
      ),
    TeamEventEntry(:final event) => TeamEventTile(
        key: key,
        event: event,
        wide: wide,
      ),
  };
}

/// O dia sem escala, dito pelo que de fato aconteceu.
///
/// Em "Rascunhos", um domingo com escala publicada **não** é um dia vazio: a
/// frase separa "nada neste dia" de "o que há já foi publicado". Trocar uma
/// pela outra esconderia uma escala que existe.
Widget _emptyDayRow({
  required bool dayIncomplete,
  required bool dayHasAny,
  required bool canManage,
  required VoidCallback onCreate,
  bool drafts = false,
}) {
  // A consulta não cobre o dia inteiro: dizer "nada marcado" poderia esconder
  // uma escala que existe. A frase é a de uma falha, com a saída dela.
  if (dayIncomplete) {
    return const AppGroupRow(
      title: 'Não carregou tudo deste dia.',
      subtitle: 'Puxe a tela para baixo para atualizar.',
      showChevron: false,
    );
  }
  if (dayHasAny && drafts) {
    return const AppGroupRow(
      title: 'Nenhum rascunho neste dia.',
      subtitle: 'O que há neste dia já foi publicado. Veja em "Todas".',
      showChevron: false,
    );
  }
  if (!canManage) {
    return const AppGroupRow(
      title: 'Nada marcado para este dia.',
      showChevron: false,
    );
  }
  return AppGroupRow(
    icon: AppIcons.plus,
    title: 'Criar escala',
    onTap: onCreate,
  );
}

/// Primeiro dia civil do [month] com compromisso em [markedDays], ou nulo.
DateTime? _firstMarkedDayInMonth(DateTime month, Map<String, int> markedDays) {
  final ultimo = DateTime(month.year, month.month + 1, 0).day;
  for (var d = 1; d <= ultimo; d++) {
    final candidato = DateTime(month.year, month.month, d);
    if ((markedDays[dateKey(candidato)] ?? 0) > 0) return candidato;
  }
  return null;
}

/// A API limita o recorte do mês em [agendaQueryLimit] itens. Se a página veio
/// cheia, dias a partir da última data devolvida podem estar incompletos.
bool _outsideRangeCoverage(
  CachedValue<List<Event>>? value,
  DateTime day,
) {
  if (value == null || value.data.length < agendaQueryLimit) return false;
  final dates = _sortedEventDays(value.data);
  return !day.isBefore(dates.last);
}

/// Quando o recorte do mês falhou mas `upcoming` está em cache, `upcoming`
/// cobre até 20 escalas — além da última data devolvida não dá para afirmar
/// que o dia está vazio.
bool _outsideUpcomingCoverage(
  CachedValue<List<Event>>? value,
  DateTime day,
) {
  if (value == null || value.data.length < 20) return false;
  final dates = _sortedEventDays(value.data);
  return !day.isBefore(dates.last);
}

List<DateTime> _sortedEventDays(List<Event> events) {
  return events.map((event) {
    final local = eventLocalTime(
      event.startsAt,
      event.timezone.isEmpty ? 'America/Sao_Paulo' : event.timezone,
    );
    return DateTime(local.year, local.month, local.day);
  }).toList()
    ..sort();
}

String _dayLabel(DateTime day, DateTime today) => capitalizeWeekday(
      DateFormat(
        day.year == today.year
            ? "EEEE, d 'de' MMMM"
            : "EEEE, d 'de' MMMM 'de' y",
        'pt_BR',
      ).format(day),
    );

class _AgendaLoading extends StatelessWidget {
  const _AgendaLoading();
  @override
  Widget build(BuildContext context) => const AppCard(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSkeleton(width: 80, height: 18),
            SizedBox(height: AppSpacing.md),
            AppSkeleton(width: 180, height: 16),
            SizedBox(height: AppSpacing.sm),
            AppSkeleton(width: 120, height: 12),
          ],
        ),
      );
}

class _AgendaError extends StatelessWidget {
  const _AgendaError({
    required this.error,
    required this.onRetry,
    this.message,
  });
  final Object error;
  final VoidCallback onRetry;
  final String? message;
  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message ??
                  (error is ApiException
                      ? (error as ApiException).message
                      : 'Não foi possível carregar a agenda.'),
            ),
            TextButton(
              onPressed: onRetry,
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      );
}
