import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_group.dart';
import '../data/event_review_repository.dart';

/// Na ficha do integrante (só liderança): a média do termômetro e as notas
/// das avaliações que quem abriu pode ler. Sem nenhuma, não aparece.
class MemberReviewsSection extends ConsumerWidget {
  const MemberReviewsSection({
    super.key,
    required this.teamId,
    required this.membershipId,
  });

  final String teamId;
  final String membershipId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref
        .watch(
          memberReviewSummaryProvider(
            (teamId: teamId, membershipId: membershipId),
          ),
        )
        .valueOrNull;
    if (summary == null || summary.entries.isEmpty) {
      return const SizedBox.shrink();
    }
    final date = DateFormat("d 'de' MMM yyyy", 'pt_BR');
    final average = summary.average;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxl),
      child: AppGroup(
        title: 'Avaliações',
        subtitle: average == null
            ? 'Só a liderança da época de cada avaliação lê.'
            : 'Média ${average.toStringAsFixed(1).replaceAll('.', ',')} em '
                '${summary.count} ${summary.count == 1 ? 'avaliação' : 'avaliações'}. '
                'Só a liderança da época de cada avaliação lê.',
        children: [
          for (final e in summary.entries)
            AppGroupRow(
              title: [
                date.format(e.startsAt),
                if (e.score != null) '${e.score}',
              ].join(' · '),
              subtitle: [
                if ((e.note ?? '').isNotEmpty) e.note!,
                'por ${e.authorName}',
              ].join('\n'),
              onTap: () => context.push('/agenda/${e.eventId}/avaliacao'),
            ),
        ],
      ),
    );
  }
}
