import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/offline_policy.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_button_styles.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../application/offline_sync_coordinator.dart';
import '../domain/event_models.dart';

/// Linha discreta na tela da escala indicando se ela e suas músicas (letra e
/// cifra) estão guardadas no aparelho para uso sem internet, com ação para
/// baixar na hora o que faltar.
class EventOfflineStatusRow extends ConsumerStatefulWidget {
  const EventOfflineStatusRow({super.key, required this.event});

  final Event event;

  @override
  ConsumerState<EventOfflineStatusRow> createState() =>
      _EventOfflineStatusRowState();
}

class _EventOfflineStatusRowState extends ConsumerState<EventOfflineStatusRow> {
  bool _saving = false;
  bool _webLimitReached = false;

  @override
  void didUpdateWidget(covariant EventOfflineStatusRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.event.id != widget.event.id) {
      _webLimitReached = false;
    }
  }

  Future<void> _saveNow() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _webLimitReached = false;
    });
    final result = await ref
        .read(offlineSyncCoordinatorProvider)
        .saveEventNow(widget.event);
    if (!mounted) return;

    setState(() {
      _saving = false;
      _webLimitReached =
          result.outcome == EventOfflineSaveOutcome.webLimitReached;
    });

    switch (result.outcome) {
      case EventOfflineSaveOutcome.networkFailed:
        showAppSnackBar(
          context,
          'Conecte-se à internet para guardar esta escala.',
          tone: AppTone.warning,
        );
      case EventOfflineSaveOutcome.rateLimited:
        showAppSnackBar(
          context,
          'Muitas solicitações seguidas. Tente novamente em instantes.',
          tone: AppTone.warning,
        );
      case EventOfflineSaveOutcome.clientError:
        showAppSnackBar(
          context,
          result.errorMessage ?? 'Não foi possível guardar esta escala.',
          tone: AppTone.danger,
        );
      case EventOfflineSaveOutcome.completed:
      case EventOfflineSaveOutcome.webLimitReached:
      case EventOfflineSaveOutcome.requestBudgetReached:
      case EventOfflineSaveOutcome.sessionInvalidated:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(offlineClockProvider)();
    if (!shouldShowEventOfflineRow(widget.event, now: now)) {
      return const SizedBox.shrink();
    }

    final query = EventOfflineQuery(
      eventId: widget.event.id,
      songIds: widget.event.songs.map((song) => song.songId),
    );
    final status = ref.watch(eventOfflineStatusProvider(query));
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColors = AppStatusColors.of(context);
    final label = formatEventOfflineStatus(status);
    final showWebLimit = _webLimitReached && !status.isComplete;

    final Widget mainRow = switch (status.availability) {
      EventOfflineAvailability.complete => Row(
          children: [
            Icon(
              AppIcons.downloadSimple,
              size: 16,
              color: statusColors.resolve(AppTone.success, scheme).foreground,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                label!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      EventOfflineAvailability.partial => Row(
          children: [
            Icon(
              AppIcons.downloadSimple,
              size: 16,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                label!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            TextButton(
              style: AppButtonStyles.compactText,
              onPressed: _saving ? null : _saveNow,
              child: _saving
                  ? const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: AppSpacing.xs),
                        Text('Guardando...'),
                      ],
                    )
                  : const Text('Guardar agora'),
            ),
          ],
        ),
      EventOfflineAvailability.none => Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: AppButtonStyles.compactText,
            onPressed: _saving ? null : _saveNow,
            icon: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(AppIcons.cloudArrowDown, size: 18),
            label: Text(
              _saving ? 'Guardando...' : 'Guardar para usar sem internet',
            ),
          ),
        ),
    };

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          mainRow,
          if (showWebLimit)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                'Limite de armazenamento do navegador atingido. '
                'Não foi possível guardar tudo.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color:
                      statusColors.resolve(AppTone.warning, scheme).foreground,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
