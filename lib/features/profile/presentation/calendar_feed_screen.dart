import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_button_styles.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_skeleton.dart';
import '../../../shared/widgets/app_states.dart';
import '../../../shared/widgets/app_submit_button.dart';
import '../../../shared/widgets/copy_with_feedback.dart';
import '../../ai_assistants/presentation/mcp_connection_widgets.dart';
import '../data/calendar_feed_repository.dart';

/// Perfil › Escalas no calendário: um link que o calendário do celular assina.
/// "Adicionar ao calendário" na escala copia uma escala só, e a cópia não
/// muda quando a escala muda; este link segue a pessoa.
class CalendarFeedScreen extends ConsumerStatefulWidget {
  const CalendarFeedScreen({super.key});

  @override
  ConsumerState<CalendarFeedScreen> createState() => _CalendarFeedScreenState();
}

class _CalendarFeedScreenState extends ConsumerState<CalendarFeedScreen> {
  /// O endereço só existe aqui, logo depois de gerado: o servidor guarda o
  /// hash, e não há como mostrá-lo de novo.
  String? _url;
  bool _busy = false;

  Future<void> _create({required bool replacing}) async {
    if (replacing) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Gerar outro link?',
        message: 'O link atual para de funcionar. Onde ele foi assinado, '
            'troque pelo novo.',
        confirmLabel: 'Gerar outro link',
      );
      if (!confirmed || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final url = await ref.read(calendarFeedRepositoryProvider).create();
      ref.invalidate(calendarFeedStatusProvider);
      if (mounted) setState(() => _url = url);
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.message, tone: AppTone.danger);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revoke() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Desligar o link?',
      message: 'O calendário que assinou para de receber as suas escalas. As '
          'que já estão nele somem na próxima atualização.',
      confirmLabel: 'Desligar o link',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(calendarFeedRepositoryProvider).revoke();
      ref.invalidate(calendarFeedStatusProvider);
      if (mounted) {
        setState(() => _url = null);
        showAppSnackBar(context, 'Link desligado.', tone: AppTone.success);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.message, tone: AppTone.danger);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(calendarFeedStatusProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Escalas no calendário')),
      body: SafeArea(
        top: false,
        child: AppContentWidth.reading(
          child: state.when(
            loading: () => const AppListSkeleton(itemCount: 3),
            error: (error, _) => AppErrorState(
              message: error is ApiException
                  ? error.message
                  : 'Não foi possível carregar o link do calendário.',
              onRetry: () => ref.invalidate(calendarFeedStatusProvider),
            ),
            data: (feed) {
              final url = _url;
              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.lg,
                  AppSpacing.screenPadding,
                  AppSpacing.xxl,
                ),
                children: [
                  Text(
                    'Suas escalas no calendário do celular, com o ensaio, '
                    'e atualizadas sozinhas: escala nova, horário trocado e '
                    'escala cancelada. Só as publicadas em que você está.',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  if (url != null) ...[
                    AppGroup(
                      children: [
                        McpCopyRow(
                          icon: AppIcons.link,
                          label: 'Seu link',
                          value: url,
                          copyTooltip: 'Copiar o link do calendário',
                          onCopy: () => copyWithFeedback(
                            context,
                            url,
                            message: 'Link copiado.',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const AppGroup(
                      title: 'Onde colar',
                      children: [
                        AppGroupRow(
                          icon: AppIcons.calendarBlank,
                          title: 'Google Agenda',
                          subtitle: 'No computador, em calendar.google.com: '
                              'Outras agendas › + › Do URL. Depois aparece '
                              'no celular também.',
                          showChevron: false,
                        ),
                        AppGroupRow(
                          icon: AppIcons.deviceMobile,
                          title: 'iPhone',
                          subtitle: 'Ajustes › Calendário › Contas › '
                              'Adicionar Conta › Outra › Adicionar '
                              'Calendário Assinado.',
                          showChevron: false,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const AppNotice(
                      icon: AppIcons.lock,
                      message: 'Quem tiver este link vê as suas escalas. Ele '
                          'aparece só agora: guarde-o onde for assinar.',
                    ),
                  ] else if (feed.active)
                    AppGroup(
                      children: [
                        AppGroupRow(
                          icon: AppIcons.link,
                          title: 'Link ligado',
                          subtitle: [
                            if (feed.createdAt != null)
                              'Desde ${DateFormat("d 'de' MMMM", 'pt_BR').format(feed.createdAt!.toLocal())}.',
                            'Para copiar de novo, gere outro: o atual para '
                                'de funcionar.',
                          ].join(' '),
                          showChevron: false,
                        ),
                      ],
                    )
                  else
                    AppSubmitButton(
                      label: 'Gerar link',
                      icon: AppIcons.link,
                      loading: _busy,
                      loadingLabel: 'Gerando o link',
                      onPressed: () => _create(replacing: false),
                    ),
                  if (feed.active || url != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        TextButton(
                          style: AppButtonStyles.compactText,
                          onPressed:
                              _busy ? null : () => _create(replacing: true),
                          child: const Text('Gerar outro link'),
                        ),
                        TextButton(
                          style: AppButtonStyles.compactText.copyWith(
                            foregroundColor:
                                WidgetStatePropertyAll(scheme.error),
                          ),
                          onPressed: _busy ? null : _revoke,
                          child: const Text('Desligar o link'),
                        ),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
