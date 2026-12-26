import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_icons.dart';
import '../data/notification_repository.dart';

/// O sino do Início. O número é azul, e não lima: é informação, e não algo que
/// espera resposta.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    return IconButton(
      tooltip: switch (unread) {
        0 => 'Notificações',
        1 => 'Notificações, 1 nova',
        _ => 'Notificações, $unread novas',
      },
      onPressed: () => context.push('/inicio/notificacoes'),
      icon: ExcludeSemantics(
        child: Badge(
          isLabelVisible: unread > 0,
          backgroundColor: scheme.primary,
          textColor: scheme.onPrimary,
          label: Text(unread > 99 ? '99+' : '$unread'),
          child: const Icon(AppIcons.bell),
        ),
      ),
    );
  }
}
