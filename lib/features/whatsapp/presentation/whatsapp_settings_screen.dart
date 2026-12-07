import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_badge.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_skeleton.dart';
import '../../../shared/widgets/app_states.dart';
import '../../../shared/widgets/app_submit_button.dart';
import '../data/whatsapp_repository.dart';
import '../domain/whatsapp_link.dart';

/// Perfil › Avisos pelo WhatsApp (`/perfil/whatsapp`).
///
/// A pessoa ativa tocando em "Ativar": o app pede um código de vínculo, abre a
/// conversa `wa.me` com a mensagem já preenchida e acompanha de 4 em 4 s até o
/// servidor confirmar a mensagem e vincular o número.
class WhatsAppSettingsScreen extends ConsumerStatefulWidget {
  const WhatsAppSettingsScreen({super.key});

  static const route = '/perfil/whatsapp';

  @override
  ConsumerState<WhatsAppSettingsScreen> createState() =>
      _WhatsAppSettingsScreenState();
}

class _WhatsAppSettingsScreenState
    extends ConsumerState<WhatsAppSettingsScreen> {
  static const _pollInterval = Duration(seconds: 4);

  Timer? _poll;
  bool _working = false;

  @override
  void dispose() {
    _stopPolling();
    super.dispose();
  }

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  void _syncPolling(WhatsAppLink? status) {
    final now = ref.read(whatsAppClockProvider)();
    final waiting = status != null && status.hasPendingCode(now);
    if (waiting && _poll == null) {
      _poll = Timer.periodic(_pollInterval, (_) {
        if (!mounted) {
          _stopPolling();
          return;
        }
        final current = ref.read(whatsAppLinkProvider).valueOrNull;
        final currentNow = ref.read(whatsAppClockProvider)();
        if (current == null || !current.hasPendingCode(currentNow)) {
          _stopPolling();
          // Atualiza a tela para sair do estado de espera assim que vencer.
          setState(() {});
          return;
        }
        ref.invalidate(whatsAppLinkProvider);
      });
    } else if (!waiting && _poll != null) {
      _stopPolling();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(whatsAppLinkProvider, (previous, next) {
      final before = previous?.valueOrNull;
      final after = next.valueOrNull;
      _syncPolling(after);
      final linkedNow =
          before != null && before.linked == null && after?.linked != null;
      if (linkedNow) {
        showAppSnackBar(
          context,
          'Avisos pelo WhatsApp ativados.',
          tone: AppTone.success,
        );
      }
    });

    final state = ref.watch(whatsAppLinkProvider);
    final now = ref.watch(whatsAppClockProvider)();

    return Scaffold(
      appBar: AppBar(title: const Text('Avisos pelo WhatsApp')),
      body: SafeArea(
        top: false,
        child: AppContentWidth.reading(
          child: state.when(
            loading: () => const AppListSkeleton(itemCount: 3),
            error: (error, _) => AppErrorState(
              message: error is ApiException
                  ? error.message
                  : 'Não foi possível carregar os avisos pelo WhatsApp.',
              onRetry: () => ref.invalidate(whatsAppLinkProvider),
            ),
            data: (whatsApp) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _syncPolling(whatsApp);
              });

              if (!whatsApp.available) {
                return const AppEmptyState(
                  icon: AppIcons.chatCircle,
                  title: 'Avisos pelo WhatsApp indisponíveis',
                  message: 'Este servidor não está mandando avisos pelo '
                      'WhatsApp no momento.',
                );
              }

              return RefreshIndicator(
                onRefresh: () => ref
                    .refresh(whatsAppLinkProvider.future)
                    .then<void>((_) {}, onError: (Object _) {}),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    AppSpacing.lg,
                    AppSpacing.screenPadding,
                    AppSpacing.xxl,
                  ),
                  children: whatsApp.isLinked
                      ? _linkedContent(context, whatsApp.linked!)
                      : _unlinkedContent(context, whatsApp, now),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _linkedContent(
    BuildContext context,
    WhatsAppLinkedPhone linked,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return [
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(AppIcons.chatCircle, color: scheme.primary, size: 22),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Número vinculado',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                const AppBadge(label: 'Ligado', tone: AppTone.success),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            SelectionArea(
              child: Text(
                linked.formattedPhone,
                style: theme.textTheme.titleLarge,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      const _WhatYouReceiveCard(),
      const SizedBox(height: AppSpacing.xl),
      OutlinedButton(
        onPressed: _working ? null : _unlink,
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.error,
          side: BorderSide(color: scheme.error.withValues(alpha: 0.45)),
        ),
        child: const Text('Desligar'),
      ),
    ];
  }

  List<Widget> _unlinkedContent(
    BuildContext context,
    WhatsAppLink whatsApp,
    DateTime now,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final code = whatsApp.linkCode;
    final isPending = whatsApp.hasPendingCode(now);
    final expired = code != null && !isPending;

    return [
      const _WhatYouReceiveCard(),
      const SizedBox(height: AppSpacing.lg),
      if (isPending) ...[
        AppNotice(
          tone: AppTone.info,
          icon: AppIcons.clock,
          title: 'Aguardando confirmação no WhatsApp',
          message: 'Envie a mensagem que abriu na conversa com o Pauta. Assim '
              'que recebermos, esta tela atualiza sozinha. O código vale até '
              '${_formatHour(code!.expiresAt)}.',
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton.icon(
          onPressed: _working ? null : () => _openUrl(code.url),
          icon: const Icon(AppIcons.chatCircle, size: 18),
          label: const Text('Abrir WhatsApp'),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextButton(
          onPressed: _working ? null : _activate,
          child: const Text('Gerar outro código'),
        ),
      ] else ...[
        if (expired) ...[
          const AppNotice(
            tone: AppTone.warning,
            icon: AppIcons.clock,
            message: 'O código anterior venceu. Toque em Ativar para gerar um '
                'novo.',
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        Text(
          'Ao tocar em Ativar, o WhatsApp abre numa conversa com o Pauta com '
          'a mensagem pronta. É só apertar enviar.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppSubmitButton(
          label: 'Ativar',
          icon: AppIcons.chatCircle,
          loading: _working,
          loadingLabel: 'Ativando',
          onPressed: _activate,
        ),
      ],
    ];
  }

  Future<void> _activate() async {
    setState(() => _working = true);
    try {
      final created =
          await ref.read(whatsAppRepositoryProvider).createLinkCode();
      ref.invalidate(whatsAppLinkProvider);
      if (!mounted) return;
      _syncPolling(created);
      final url = created.linkCode?.url;
      if (url != null) {
        await _openUrl(url);
      }
    } on ApiException catch (e) {
      if (e.code == 'WHATSAPP_UNAVAILABLE') {
        ref.invalidate(whatsAppLinkProvider);
      }
      if (mounted) {
        showAppSnackBar(context, e.message, tone: AppTone.danger);
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url.trim());
    bool ok;
    if (uri == null) {
      ok = false;
    } else {
      try {
        ok = await ref.read(whatsAppUrlLauncherProvider)(uri);
      } catch (_) {
        ok = false;
      }
    }
    if (!ok && mounted) {
      showAppSnackBar(
        context,
        'Não foi possível abrir o WhatsApp.',
        tone: AppTone.danger,
      );
    }
  }

  Future<void> _unlink() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Desligar avisos pelo WhatsApp?',
      message: 'Você deixa de receber avisos de escala e lembretes pelo '
          'WhatsApp. Os avisos no aplicativo continuam funcionando.',
      confirmLabel: 'Desligar',
      cancelLabel: 'Manter ligado',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _working = true);
    try {
      await ref.read(whatsAppRepositoryProvider).unlink();
      _stopPolling();
      ref.invalidate(whatsAppLinkProvider);
      if (mounted) {
        showAppSnackBar(
          context,
          'Avisos pelo WhatsApp desligados.',
          tone: AppTone.success,
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        showAppSnackBar(context, e.message, tone: AppTone.danger);
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  String _formatHour(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

class _WhatYouReceiveCard extends StatelessWidget {
  const _WhatYouReceiveCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              'O que você recebe',
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Na segunda da semana de cada escala sua, o pedido de '
            'confirmação, com Confirmo direto no WhatsApp; na véspera, um '
            'lembrete. Imprevisto se avisa pela escala, no app.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Para parar, desligue aqui ou responda SAIR no WhatsApp.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
