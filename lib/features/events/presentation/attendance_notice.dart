import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_button_styles.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_notice.dart';
import '../application/attendance_queue.dart';

Future<void> _discard(
  BuildContext context,
  WidgetRef ref,
  AttendanceKey key,
) async {
  try {
    await ref.read(attendanceQueueProvider.notifier).discard(key);
  } on ApiException catch (error) {
    if (context.mounted) {
      showAppSnackBar(context, error.message, tone: AppTone.danger);
    }
  }
}

class PendingAttendanceNotice extends ConsumerWidget {
  const PendingAttendanceNotice({
    super.key,
    required this.attendanceKey,
    required this.entry,
    required this.onChange,
  });

  final AttendanceKey attendanceKey;
  final AttendanceEntry entry;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = attendanceKey.$2 == AttendanceKind.service;
    final yes = entry.answer!;
    return AppNotice(
      tone: AppTone.info,
      icon: AppIcons.clock,
      title: service
          ? (yes ? 'Você confirmou presença' : 'Você avisou que surgiu um imprevisto')
          : (yes ? 'Você vai ao ensaio' : 'Você não vai ao ensaio'),
      message: 'Vai ser enviada quando houver internet.',
      action: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          TextButton(
            style: AppButtonStyles.compactText,
            onPressed: entry.sending ? null : onChange,
            child: Text(
              service
                  ? (yes ? 'Imprevisto' : 'Agora posso')
                  : (yes ? 'Não vou mais' : 'Agora vou'),
            ),
          ),
          TextButton(
            style: AppButtonStyles.compactText,
            onPressed: entry.sending || onChange == null
                ? null
                : () => _discard(context, ref, attendanceKey),
            child: const Text('Desfazer'),
          ),
        ],
      ),
    );
  }
}

/// Também aparece quando o GET falha ou a faixa de presença já não se aplica.
class AttendanceErrors extends ConsumerWidget {
  const AttendanceErrors(this.eventId, {super.key});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(attendanceQueueProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final kind in AttendanceKind.values)
          if (entries[(eventId, kind)]?.error case final error?)
            AppNotice(
              tone: AppTone.danger,
              liveRegion: true,
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              title: kind == AttendanceKind.service
                  ? 'Sua resposta de presença não foi enviada'
                  : 'Sua resposta sobre o ensaio não foi enviada',
              message: error,
              action: TextButton(
                onPressed: () => _discard(context, ref, (eventId, kind)),
                child: const Text('Entendi'),
              ),
            ),
      ],
    );
  }
}
