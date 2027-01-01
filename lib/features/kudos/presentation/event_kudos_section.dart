import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/section_header.dart';
import '../../events/domain/event_models.dart';
import '../data/kudo_repository.dart';
import '../domain/kudo.dart';
import 'kudo_widgets.dart';

/// "Elogios" na escala que já aconteceu: o que a equipe escreveu e, para
/// quem serviu nela, o botão de elogiar um colega. Some inteira quando não há
/// elogio nem quem possa elogiar, e quando a consulta falha — a escala
/// funciona sem ela.
class EventKudosSection extends ConsumerWidget {
  const EventKudosSection({super.key, required this.event});

  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(eventKudosProvider(event.id)).valueOrNull;
    if (data == null || (data.kudos.isEmpty && data.recipients.isEmpty)) {
      return const SizedBox.shrink();
    }
    void reload() => ref.invalidate(eventKudosProvider(event.id));

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Elogios',
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            trailing: data.recipients.isNotEmpty
                ? TextButton.icon(
                    onPressed: () => _compose(context, ref, data, reload),
                    icon: const Icon(AppIcons.handHeart, size: 18),
                    label: const Text('Elogiar'),
                  )
                : null,
          ),
          if (data.kudos.isEmpty)
            Text(
              'Agradeça a quem serviu com você nesta escala.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            )
          else
            AppGroup(
              children: [
                for (final kudo in data.kudos)
                  KudoRow(kudo: kudo, teamId: event.teamId, onChanged: reload),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _compose(
    BuildContext context,
    WidgetRef ref,
    EventKudos data,
    VoidCallback reload,
  ) async {
    final people = {
      for (final group in event.assignments)
        for (final m in group.members) m.membershipId: m,
    };
    final sent = await showKudoComposeSheet(
      context,
      title: 'Elogiar',
      sendLabel: 'Mandar elogio',
      recipients: [
        for (final id in data.recipients)
          if (people[id] case final m?)
            (id: id, name: m.displayName, imageUrl: m.avatarUrl),
      ],
      presets: kudoPresets,
      hint: 'Obrigado pela guitarra de domingo',
      onSend: (recipientId, text) =>
          ref.read(kudoRepositoryProvider).send(event.id, recipientId, text),
    );
    if (!sent) return;
    reload();
    if (context.mounted) {
      showAppSnackBar(context, 'Elogio enviado.', tone: AppTone.success);
    }
  }
}
