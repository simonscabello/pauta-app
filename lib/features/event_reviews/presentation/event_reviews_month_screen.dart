import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/date/civil_date.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_button_styles.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../events/data/agenda_provider.dart';
import '../../events/domain/event_datetime.dart';
import '../../team/data/team_repository.dart';
import '../data/event_review_repository.dart';

/// As escalas de um mês que esperam a minha avaliação. Um mês por vez: o
/// acúmulo antigo existe, mas não vira uma pilha na frente de quem lidera.
/// Ver docs/produto/avaliacoes.md.
class EventReviewsMonthScreen extends ConsumerStatefulWidget {
  const EventReviewsMonthScreen({
    super.key,
    required this.teamId,
    this.initialMonth,
  });

  final String teamId;

  /// `AAAA-MM`. Sem ele (ou inválido), o mês atual.
  final String? initialMonth;

  @override
  ConsumerState<EventReviewsMonthScreen> createState() =>
      _EventReviewsMonthScreenState();
}

class _EventReviewsMonthScreenState
    extends ConsumerState<EventReviewsMonthScreen> {
  late final DateTime _thisMonth = _currentMonth();
  late DateTime _month = _parseMonth(widget.initialMonth) ?? _thisMonth;

  static DateTime _currentMonth() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  static DateTime? _parseMonth(String? value) {
    final match = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(value ?? '');
    if (match == null) return null;
    final month = int.parse(match[2]!);
    if (month < 1 || month > 12) return null;
    return DateTime(int.parse(match[1]!), month);
  }

  void _moveMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timezone =
        ref.watch(teamProvider(widget.teamId)).valueOrNull?.timezone ??
            'America/Sao_Paulo';
    final range = agendaMonthRange(_month);
    final key = (teamId: widget.teamId, from: range.from, to: range.to);
    final pending = ref.watch(pendingReviewsInMonthProvider(key));
    // O mês atual é o último: escala futura não se avalia.
    final atLastMonth = !_month.isBefore(_thisMonth);

    return Scaffold(
      appBar: AppBar(title: const Text('Avaliar escalas')),
      body: SafeArea(
        top: false,
        child: AppContentWidth(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.sm,
              AppSpacing.screenPadding,
              AppSpacing.xl,
            ),
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Mês anterior',
                    onPressed: () => _moveMonth(-1),
                    icon: const Icon(AppIcons.caretLeft),
                  ),
                  Expanded(
                    child: Text(
                      monthYearLabel(_month),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Próximo mês',
                    onPressed: atLastMonth ? null : () => _moveMonth(1),
                    icon: const Icon(AppIcons.caretRight),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              pending.when(
                skipLoadingOnReload: true,
                loading: () => const Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => AppNotice(
                  tone: AppTone.danger,
                  message: error is ApiException
                      ? error.message
                      : 'Não foi possível carregar as escalas.',
                  action: TextButton(
                    onPressed: () =>
                        ref.invalidate(pendingReviewsInMonthProvider(key)),
                    child: const Text('Tentar de novo'),
                  ),
                ),
                data: (items) {
                  if (items.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xl,
                      ),
                      // O mês vazio dá o próximo passo: sem ele, quem abre o
                      // atalho sem pendência recente via só uma frase.
                      child: Column(
                        children: [
                          Text(
                            'Nada para avaliar em '
                            '${DateFormat('MMMM', 'pt_BR').format(_month)}.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextButton.icon(
                            style: AppButtonStyles.compactText,
                            onPressed: () => _moveMonth(-1),
                            icon: const Icon(AppIcons.caretLeft, size: 18),
                            label: Text(
                              'Ver ${DateFormat('MMMM', 'pt_BR').format(
                                DateTime(_month.year, _month.month - 1),
                              )}',
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          left: AppSpacing.xs,
                          bottom: AppSpacing.sm,
                        ),
                        child: Text(
                          items.length == 1
                              ? '1 para avaliar'
                              : '${items.length} para avaliar',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      AppGroup(
                        dividerIndent: AppGroup.textIndent,
                        children: [
                          for (final item in items)
                            AppGroupRow(
                              title: formatEventWeekdayDate(
                                item.startsAt,
                                timezone,
                              ),
                              subtitle: item.title,
                              onTap: () => context
                                  .push('/agenda/${item.eventId}/avaliacao'),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
