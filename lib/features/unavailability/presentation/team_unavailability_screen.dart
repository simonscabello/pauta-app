import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/date/civil_date.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_button_styles.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_choice_bar.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_month_grid.dart';
import '../../../shared/widgets/app_states.dart';
import '../../auth/application/auth_controller.dart';
import '../../events/data/agenda_provider.dart';
import '../../events/domain/event_datetime.dart';
import '../../events/domain/event_models.dart';
import '../../team/data/team_repository.dart';
import '../data/unavailability_repository.dart';
import '../domain/unavailability_models.dart';
import 'unavailability_summary_view.dart';

/// O mês da equipe: quem avisou que não pode, e em que dia.
///
/// A indisponibilidade já existia dos dois lados — o integrante marcava os dias
/// e a escala mostrava o aviso —, mas só **dentro** de uma escala já criada. O
/// líder que planeja o mês descobria a ausência tarde: depois de escalar. Aqui
/// ele vê o mês antes de montar qualquer coisa.
///
/// Para quem lidera há uma segunda aba, **"Por pessoa"**
/// ([UnavailabilitySummaryView]): quem mais avisou que não podia num período,
/// e quem ficou livre sem ser chamado.
class TeamUnavailabilityScreen extends ConsumerStatefulWidget {
  const TeamUnavailabilityScreen({super.key, required this.teamId});

  final String teamId;

  @override
  ConsumerState<TeamUnavailabilityScreen> createState() =>
      _TeamUnavailabilityScreenState();
}

/// As duas leituras: o mês (quem não pode em cada dia) e a pessoa (quem mais
/// avisou, quem ficou livre sem ser chamado).
enum _View { calendar, people }

class _TeamUnavailabilityScreenState
    extends ConsumerState<TeamUnavailabilityScreen> {
  late DateTime _month = _monthOf(DateTime.now());
  _View _view = _View.calendar;

  /// O dia tocado na grade: fica marcado, e a lista rola até ele.
  DateTime? _selected;

  /// Nulo = a equipe inteira. Com alguém escolhido, o calendário responde
  /// "quando o João não pode?", que é a pergunta de quem já sabe de quem
  /// precisa e procura o domingo em que ele está livre.
  String? _memberFilter;

  static DateTime _monthOf(DateTime date) => DateTime(date.year, date.month);

  void _setMonth(DateTime month) {
    setState(() {
      _month = _monthOf(month);
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final key = (
      teamId: widget.teamId,
      year: _month.year,
      month: _month.month,
    );
    final unavailability = ref.watch(teamUnavailabilityProvider(key));
    final members = ref.watch(membersProvider(widget.teamId)).valueOrNull;
    // "Por pessoa" cruza as ausências com as escalas, e isso é relatório:
    // só quem lidera lê (a API responde 403 para o resto). O calendário
    // continua de todos.
    final canManage = ref
            .watch(authControllerProvider)
            .teams
            .where((team) => team.teamId == widget.teamId)
            .firstOrNull
            ?.canManage ??
        false;
    final view = canManage ? _view : _View.calendar;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quem não pode'),
        actions: [
          if (view == _View.calendar && members != null && members.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: 'Filtrar por pessoa',
              icon: Icon(
                _memberFilter == null
                    ? AppIcons.funnel
                    : AppIcons.funnel,
              ),
              onSelected: (value) => setState(
                () => _memberFilter = value.isEmpty ? null : value,
              ),
              itemBuilder: (_) => [
                const PopupMenuItem(value: '', child: Text('Todo mundo')),
                for (final member in members)
                  PopupMenuItem(
                    value: member.id,
                    child: Text(member.displayName),
                  ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        // Leitura, e não a largura toda: num monitor cada dia do calendário
        // virava uma faixa de 140 pixels.
        child: AppContentWidth.reading(
          child: Column(
            children: [
              if (canManage)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    AppSpacing.md,
                    AppSpacing.screenPadding,
                    0,
                  ),
                  child: AppChoiceBar<_View>(
                    expanded: true,
                    value: view,
                    onChanged: (value) => setState(() => _view = value),
                    options: const [
                      AppChoice(
                        value: _View.calendar,
                        label: 'Calendário',
                        icon: AppIcons.calendar,
                      ),
                      AppChoice(
                        value: _View.people,
                        label: 'Por pessoa',
                        icon: AppIcons.users,
                      ),
                    ],
                  ),
                ),
              if (view == _View.people)
                Expanded(
                  child: UnavailabilitySummaryView(teamId: widget.teamId),
                )
              else ...[
                Expanded(
                  child: unavailability.when(
                    loading: () => const AppLoading(),
                    error: (error, _) => AppErrorState(
                      message: error is ApiException
                          ? error.message
                          : 'Não foi possível carregar o calendário.',
                      onRetry: () =>
                          ref.invalidate(teamUnavailabilityProvider(key)),
                    ),
                    data: (all) {
                      final visible = _memberFilter == null
                          ? all
                          : all
                              .where(
                                (item) => item.membershipId == _memberFilter,
                              )
                              .toList();
                      return _MonthBody(
                        teamId: widget.teamId,
                        month: _month,
                        selected: _selected,
                        onSelected: (day) => setState(() => _selected = day),
                        onMonthChanged: _setMonth,
                        items: visible,
                        filteredName: _memberFilter == null
                            ? null
                            : members
                                ?.where((m) => m.id == _memberFilter)
                                .firstOrNull
                                ?.displayName,
                        onRefresh: () async =>
                            ref.refresh(teamUnavailabilityProvider(key).future),
                        showAnswers: canManage,
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// O mês no mesmo desenho da Agenda: a grade num cartão, com o cabeçalho e a
/// legenda dentro, e embaixo um grupo por dia, com quem não pode e o motivo.
/// Antes a grade e a lista ficavam soltas no fundo da tela, e cada dia era só
/// uma linha de nomes separados por vírgula.
class _MonthBody extends ConsumerStatefulWidget {
  const _MonthBody({
    required this.teamId,
    required this.month,
    required this.selected,
    required this.onSelected,
    required this.onMonthChanged,
    required this.items,
    required this.filteredName,
    required this.onRefresh,
    this.showAnswers = false,
  });

  /// Quem lidera vê quantos já responderam sobre o mês.
  final bool showAnswers;

  final String teamId;
  final DateTime month;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelected;
  final ValueChanged<DateTime> onMonthChanged;
  final List<Unavailability> items;

  /// Nome de quem está filtrado, para o vazio dizer de quem ele fala.
  final String? filteredName;
  final Future<void> Function() onRefresh;

  @override
  ConsumerState<_MonthBody> createState() => _MonthBodyState();
}

class _MonthBodyState extends ConsumerState<_MonthBody> {
  final _dayKeys = <int, GlobalKey>{};

  void _select(DateTime day, {required bool hasPeople}) {
    widget.onSelected(day);
    if (!hasPeople) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _dayKeys[day.day]?.currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 250),
          alignment: 0.05,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final month = widget.month;

    final byDay = <int, List<Unavailability>>{};
    for (final item in widget.items) {
      if (item.date.year != month.year || item.date.month != month.month) {
        continue;
      }
      byDay.putIfAbsent(item.date.day, () => []).add(item);
    }
    final days = byDay.keys.toList()..sort();

    // As escalas do mês, para o dia que já tem uma levar a ela.
    final events = ref
            .watch(agendaMonthProvider((widget.teamId, month)))
            .valueOrNull
            ?.data ??
        const <Event>[];
    List<Event> eventsOn(int day) => events.where((event) {
          final local = eventLocalTime(
            event.startsAt,
            event.timezone.isEmpty ? 'America/Sao_Paulo' : event.timezone,
          );
          return local.year == month.year &&
              local.month == month.month &&
              local.day == day;
        }).toList()
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selected = widget.selected;

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          AppSpacing.lg,
          AppSpacing.screenPadding,
          AppSpacing.xxl,
        ),
        children: [
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Mês anterior',
                      onPressed: () => widget.onMonthChanged(
                        DateTime(month.year, month.month - 1),
                      ),
                      icon: const Icon(AppIcons.caretLeft),
                    ),
                    Expanded(
                      child: Text(
                        monthYearLabel(month),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Próximo mês',
                      onPressed: () => widget.onMonthChanged(
                        DateTime(month.year, month.month + 1),
                      ),
                      icon: const Icon(AppIcons.caretRight),
                    ),
                  ],
                ),
                AppMonthGrid(
                  month: month,
                  today: today,
                  keyPrefix: 'quem-nao-pode-',
                  describe: (day) {
                    final count = day.month == month.month
                        ? (byDay[day.day] ?? const []).length
                        : 0;
                    return AppMonthDay(
                      selected: selected != null &&
                          dateKey(day) == dateKey(selected),
                      marks: count,
                      markTone: AppTone.warning,
                      detail: count == 0
                          ? null
                          : count == 1
                              ? '1 pessoa não pode'
                              : '$count pessoas não podem',
                    );
                  },
                  onTap: (day) => _select(
                    day,
                    hasPeople: day.month == month.month &&
                        byDay.containsKey(day.day),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                  child: Row(
                    children: [
                      const AppDayLegendChip(tone: AppTone.warning),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'Alguém não pode',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                      TextButton(
                        style: AppButtonStyles.link,
                        onPressed: () {
                          if (today.year != month.year ||
                              today.month != month.month) {
                            widget.onMonthChanged(today);
                          }
                          widget.onSelected(today);
                        },
                        child: const Text('Hoje'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // O mês que passou não tem o que responder.
          if (widget.showAnswers &&
              !DateTime(month.year, month.month + 1).isBefore(
                DateTime(today.year, today.month + 1),
              ))
            _MonthAnswersRow(
              teamId: widget.teamId,
              month: month,
            ),
          if (days.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                widget.filteredName == null
                    ? 'Ninguém avisou que não pode neste mês.'
                    : '${widget.filteredName} não marcou nenhum dia neste mês.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            )
          else
            for (final day in days)
              Padding(
                key: _dayKeys.putIfAbsent(day, GlobalKey.new),
                padding: const EdgeInsets.only(top: AppSpacing.lg),
                child: AppGroup(
                  title: capitalizeWeekday(
                    DateFormat("EEEE, d 'de' MMMM", 'pt_BR')
                        .format(DateTime(month.year, month.month, day)),
                  ),
                  dividerIndent: _PersonRow.indent,
                  children: [
                    for (final person in byDay[day]!)
                      _PersonRow(person: person),
                    // Já há escala no dia: a pergunta seguinte é quem está
                    // nela. Criar escala a partir de uma ausência não entra.
                    for (final event in eventsOn(day))
                      AppGroupRow(
                        icon: AppIcons.calendarDots,
                        title: eventsOn(day).length == 1
                            ? 'Ver escala'
                            : 'Ver ${event.servicesSummary}',
                        onTap: () => context.push('/agenda/${event.id}'),
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// "5 de 8 já responderam sobre janeiro": marcaram um dia ou disseram que
/// podem todos. O subtítulo diz quem falta, para quem lidera cobrar antes de
/// montar o mês.
class _MonthAnswersRow extends ConsumerWidget {
  const _MonthAnswersRow({required this.teamId, required this.month});

  final String teamId;
  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final answers = ref
        .watch(
          teamMonthAnswersProvider(
            (teamId: teamId, year: month.year, month: month.month),
          ),
        )
        .valueOrNull;
    if (answers == null || answers.isEmpty) return const SizedBox.shrink();
    final missing = [
      for (final a in answers)
        if (a.answer == null) a.displayName,
    ];
    final answered = answers.length - missing.length;
    final name = DateFormat('MMMM', 'pt_BR').format(month);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: AppGroup(
        children: [
          AppGroupRow(
            icon: AppIcons.userCheck,
            title: '$answered de ${answers.length} já responderam '
                'sobre $name',
            subtitle: missing.isEmpty
                ? 'Todo mundo marcou os dias ou disse que pode todos.'
                : 'Falta${missing.length == 1 ? '' : 'm'}: '
                    '${missing.take(3).join(', ')}'
                    '${missing.length > 3 ? ' e mais ${missing.length - 3}' : ''}',
            showChevron: false,
          ),
        ],
      ),
    );
  }
}

/// Quem não pode: a foto, o nome e, se deu, o motivo.
class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person});

  final Unavailability person;

  static const double _avatarRadius = 18;
  static const double indent =
      AppSpacing.lg + _avatarRadius * 2 + AppSpacing.md;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = person.displayName ?? 'Alguém';
    final reason = person.reason;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          AppAvatar(name: name, radius: _avatarRadius),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: theme.textTheme.titleSmall),
                if (reason != null && reason.isNotEmpty)
                  Text(
                    reason,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
