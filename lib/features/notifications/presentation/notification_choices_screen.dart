import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../auth/application/auth_controller.dart';
import '../domain/notification_group.dart';

/// Quais avisos tocam no celular. Vale para a conta, em todos os aparelhos e
/// equipes; o que está desligado continua na lista de notificações.
class NotificationChoicesScreen extends ConsumerStatefulWidget {
  const NotificationChoicesScreen({super.key});

  @override
  ConsumerState<NotificationChoicesScreen> createState() =>
      _NotificationChoicesScreenState();
}

class _NotificationChoicesScreenState
    extends ConsumerState<NotificationChoicesScreen> {
  bool _saving = false;

  Future<void> _toggle(String id, bool on) async {
    final muted = {
      ...?ref.read(authControllerProvider).user?.mutedNotifications,
    };
    on ? muted.remove(id) : muted.add(id);
    setState(() => _saving = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .updateProfile(mutedNotifications: muted.toList());
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.message, tone: AppTone.danger);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final muted = auth.user?.mutedNotifications ?? const [];

    Widget row(NotificationGroup group) {
      final on = !muted.contains(group.id);
      return MergeSemantics(
        child: AppGroupRow(
          title: group.title,
          subtitle: group.subtitle,
          onTap: _saving ? null : () => _toggle(group.id, !on),
          trailing: Switch(
            value: on,
            onChanged: _saving ? null : (value) => _toggle(group.id, value),
          ),
        ),
      );
    }

    Widget group(String title, List<NotificationGroup> groups) => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xl),
          child: AppGroup(
            title: title,
            dividerIndent: AppGroup.textIndent,
            children: [for (final item in groups) row(item)],
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Escolher avisos')),
      body: SafeArea(
        top: false,
        child: AppContentWidth.reading(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.lg,
              AppSpacing.screenPadding,
              AppSpacing.xxl,
            ),
            children: [
              if (auth.user?.pushEnabled == false) ...[
                const AppNotice(
                  icon: AppIcons.bellSlash,
                  title: 'Os avisos estão desligados',
                  message: 'Nada toca até você ligá-los no Perfil.',
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              const AppGroup(
                children: [
                  AppGroupRow(
                    icon: AppIcons.calendarCheck,
                    title: 'Escala publicada, mudada ou cancelada',
                    subtitle: 'Sempre avisa',
                  ),
                ],
              ),
              group('Minhas escalas', scheduleNotificationGroups),
              group('Equipe', teamNotificationGroups),
              if (auth.teams.any((team) => team.canManage))
                group('Liderança', leaderNotificationGroups),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'O aviso desligado não toca, mas continua em Notificações. '
                'Os avisos pelo WhatsApp não mudam.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
