import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_states.dart';
import '../../events/domain/event_datetime.dart';
import '../../team/data/team_repository.dart';
import '../data/kudo_repository.dart';
import '../domain/kudo.dart';
import 'kudo_widgets.dart';

/// Os elogios e parabéns que eu recebi nos últimos 30 dias. Destino do push
/// de parabéns e do atalho do Início.
class ReceivedKudosScreen extends ConsumerWidget {
  const ReceivedKudosScreen({super.key, required this.teamId});

  final String teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kudos = ref.watch(receivedKudosProvider(teamId));
    final timezone = ref.watch(teamProvider(teamId)).valueOrNull?.timezone ??
        'America/Sao_Paulo';
    void reload() => ref.invalidate(receivedKudosProvider(teamId));

    return Scaffold(
      appBar: AppBar(title: const Text('Elogios')),
      body: SafeArea(
        top: false,
        child: kudos.when(
          loading: () => const AppLoading(),
          error: (e, _) => AppErrorState(
            message: e is ApiException ? e.message : 'Tente de novo.',
            onRetry: reload,
          ),
          data: (list) => list.isEmpty
              ? const AppEmptyState(
                  icon: AppIcons.handHeart,
                  title: 'Nenhum elogio nos últimos 30 dias',
                  message: 'Depois do culto, quem serviu com você pode '
                      'elogiar pela escala.',
                )
              : RefreshIndicator(
                  onRefresh: () =>
                      ref.refresh(receivedKudosProvider(teamId).future),
                  child: AppContentWidth(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screenPadding,
                        AppSpacing.lg,
                        AppSpacing.screenPadding,
                        AppSpacing.xxxl,
                      ),
                      children: [
                        AppGroup(
                          children: [
                            for (final kudo in list)
                              InkWell(
                                onTap: kudo.eventId == null
                                    ? null
                                    : () =>
                                        context.push('/agenda/${kudo.eventId}'),
                                child: KudoRow(
                                  kudo: kudo,
                                  teamId: teamId,
                                  onChanged: reload,
                                  showRecipient: false,
                                  detail: _detail(kudo, timezone),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  static String _detail(Kudo kudo, String timezone) {
    final startsAt = kudo.eventStartsAt;
    if (kudo.birthday || startsAt == null) return 'Pelo seu aniversário';
    return 'Escala de ${formatEventWeekdayDate(startsAt.toUtc(), timezone).toLowerCase()}';
  }
}
