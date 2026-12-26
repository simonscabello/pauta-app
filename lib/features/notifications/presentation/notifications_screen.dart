import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/push/push_coordinator.dart';
import '../../../core/push/push_service.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_skeleton.dart';
import '../../../shared/widgets/app_states.dart';
import '../../auth/application/auth_controller.dart';
import '../data/notification_repository.dart';
import '../domain/app_notification.dart';

/// O que o Pauta avisou nos últimos 30 dias, em todas as equipes da pessoa.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);
    final showTeam = ref.watch(
      authControllerProvider.select((auth) => auth.teams.length > 1),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificações'),
        actions: [
          IconButton(
            tooltip: 'Escolher avisos',
            onPressed: () => context.push('/perfil/avisos'),
            icon: const Icon(AppIcons.slidersHorizontal),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: AppContentWidth.reading(
          child: notifications.when(
            loading: () => const AppListSkeleton(itemCount: 5),
            error: (error, _) => AppErrorState(
              message: error is ApiException
                  ? error.message
                  : 'Não foi possível carregar as notificações.',
              onRetry: () => ref.invalidate(notificationsProvider),
            ),
            data: (items) => items.isEmpty
                ? const AppEmptyState(
                    icon: AppIcons.bell,
                    title: 'Nenhuma notificação',
                    message: 'O que o Pauta avisar aparece aqui e fica por '
                        '30 dias.',
                  )
                : RefreshIndicator(
                    onRefresh: () => ref.refresh(notificationsProvider.future),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screenPadding,
                        AppSpacing.lg,
                        AppSpacing.screenPadding,
                        AppSpacing.xxl,
                      ),
                      children: [
                        for (final (index, section)
                            in notificationSections(items, DateTime.now())
                                .indexed) ...[
                          if (index > 0) const SizedBox(height: AppSpacing.xl),
                          AppGroup(
                            title: section.title,
                            children: [
                              for (final item in section.items)
                                _NotificationRow(
                                  item: item,
                                  showTeam: showTeam,
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _NotificationRow extends ConsumerWidget {
  const _NotificationRow({required this.item, required this.showTeam});

  final AppNotification item;
  final bool showTeam;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return AppGroupRow(
      leading: Icon(
        _iconFor(item.kind),
        size: 22,
        color: item.unread ? scheme.primary : scheme.onSurfaceVariant,
      ),
      title: item.title,
      subtitle: [
        if (item.body case final body? when body.isNotEmpty) body,
        [if (showTeam) item.teamName, _when(item.sentAt)].join(' · '),
      ].join('\n'),
      trailing: item.unread
          ? Semantics(
              label: 'Nova',
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            )
          : null,
      onTap: () => ref.read(pushCoordinatorProvider).open(
            PushTap(route: item.route, teamId: item.teamId, kind: item.kind),
            keepBack: true,
          ),
    );
  }

  static String _when(DateTime sentAt) {
    final local = sentAt.toLocal();
    final now = DateTime.now();
    final time = DateFormat('HH:mm', 'pt_BR').format(local);
    if (DateUtils.isSameDay(local, now)) return time;
    return '${DateFormat("d 'de' MMM", 'pt_BR').format(local)}, $time';
  }

  static IconData _iconFor(String kind) {
    if (kind.startsWith('SETLIST') || kind == 'NEW_SONGS_REMINDER') {
      return AppIcons.musicNotes;
    }
    if (kind.startsWith('SUGGESTION')) return AppIcons.lightbulb;
    if (kind.startsWith('TEAM_EVENT')) return AppIcons.calendarDots;
    return switch (kind) {
      'KUDO_RECEIVED' => AppIcons.handHeart,
      'INVITE_ACCEPTED' => AppIcons.userPlus,
      'COVER_NEEDED' || 'COVER_OFFERED' => AppIcons.arrowsLeftRight,
      'PRESENCE_DECLINED' || 'UNAVAILABLE_ASSIGNED' => AppIcons.warningCircle,
      'PRESENCE_REMINDER' || 'PRESENCE_CONFIRMED' => AppIcons.checkCircle,
      'SCHEDULE_CANCELLED' ||
      'SCHEDULE_UNPUBLISHED' ||
      'ASSIGNMENT_REMOVED' ||
      'AVAILABILITY_NUDGE' =>
        AppIcons.calendarX,
      _ => AppIcons.calendarCheck,
    };
  }
}
