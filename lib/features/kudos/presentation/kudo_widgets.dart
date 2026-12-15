import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/responsive/adaptive_dialog.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_labeled_field.dart';
import '../../../shared/widgets/app_menu_item.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_submit_button.dart';
import '../../../shared/widgets/report_content_sheet.dart';
import '../data/kudo_repository.dart';
import '../domain/kudo.dart';

/// Abre a folha de escrever o elogio. Com mais de um [recipients], a pessoa
/// escolhe a quem; com um só, ele vem escolhido. Devolve `true` se mandou.
Future<bool> showKudoComposeSheet(
  BuildContext context, {
  required String title,
  required String sendLabel,
  required List<({String id, String name})> recipients,
  required List<String> presets,
  required String hint,
  required Future<void> Function(String recipientId, String text) onSend,
}) async {
  final sent = await showAdaptiveSheet<bool>(
    context: context,
    maxWidth: 480,
    builder: (_) => _ComposeSheet(
      title: title,
      sendLabel: sendLabel,
      recipients: recipients,
      presets: presets,
      hint: hint,
      onSend: onSend,
    ),
  );
  return sent == true;
}

class _ComposeSheet extends StatefulWidget {
  const _ComposeSheet({
    required this.title,
    required this.sendLabel,
    required this.recipients,
    required this.presets,
    required this.hint,
    required this.onSend,
  });

  final String title;
  final String sendLabel;
  final List<({String id, String name})> recipients;
  final List<String> presets;
  final String hint;
  final Future<void> Function(String recipientId, String text) onSend;

  @override
  State<_ComposeSheet> createState() => _ComposeSheetState();
}

class _ComposeSheetState extends State<_ComposeSheet> {
  final _text = TextEditingController();
  late String? _recipient =
      widget.recipients.length == 1 ? widget.recipients.first.id : null;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (_recipient == null || text.isEmpty) {
      setState(
        () => _error = _recipient == null
            ? 'Escolha quem vai receber.'
            : 'Escreva o elogio ou toque numa frase pronta.',
      );
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.onSend(_recipient!, text);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final single = widget.recipients.length == 1;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: theme.textTheme.titleLarge),
            if (single) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Para ${widget.recipients.first.name}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ] else ...[
              const SizedBox(height: AppSpacing.lg),
              AppLabeledField(
                label: 'Para quem',
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final r in widget.recipients)
                      ChoiceChip(
                        label: Text(r.name),
                        selected: _recipient == r.id,
                        onSelected: (_) => setState(() => _recipient = r.id),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final preset in widget.presets)
                  ActionChip(
                    label: Text(preset),
                    onPressed: () => setState(() => _text.text = preset),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppLabeledField(
              label: 'Mensagem',
              child: TextField(
                controller: _text,
                maxLength: kudoTextMax,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(hintText: widget.hint),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppNotice(
                tone: AppTone.danger,
                message: _error!,
                liveRegion: true,
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppSubmitButton(
              label: widget.sendLabel,
              loadingLabel: 'Enviando',
              loading: _sending,
              onPressed: _send,
            ),
          ],
        ),
      ),
    );
  }
}

/// Um elogio numa lista: quem para quem, o texto, e o ⋮ com apagar e
/// denunciar. [showRecipient] some onde o destinatário já é óbvio (os meus
/// recebidos).
class KudoRow extends ConsumerWidget {
  const KudoRow({
    super.key,
    required this.kudo,
    required this.teamId,
    required this.onChanged,
    this.showRecipient = true,
    this.detail,
  });

  final Kudo kudo;
  final String teamId;
  final VoidCallback onChanged;
  final bool showRecipient;

  /// Linha de baixo opcional ("Escala de 14 de dezembro").
  final String? detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final who = showRecipient
        ? '${kudo.authorName} para ${kudo.recipientName}'
        : kudo.authorName;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              kudo.birthday ? AppIcons.cake : AppIcons.handHeart,
              size: 20,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(who, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(kudo.text, style: theme.textTheme.bodyMedium),
                if (detail != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Mais opções',
            icon: const Icon(AppIcons.dotsThreeVertical),
            onSelected: (value) => value == 'delete'
                ? _delete(context, ref)
                : showReportContentSheet(
                    context,
                    kind: ReportKind.kudo,
                    targetId: kudo.id,
                    subject: '${kudo.authorName}: “${kudo.text}”',
                  ),
            itemBuilder: (_) => [
              if (!kudo.mine)
                appMenuItem(
                  value: 'report',
                  icon: AppIcons.flag,
                  label: 'Denunciar',
                ),
              if (kudo.canDelete)
                appMenuItem(
                  value: 'delete',
                  icon: AppIcons.trash,
                  label: 'Apagar elogio',
                  destructive: true,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Apagar elogio?',
      message: 'Ele some para a equipe inteira.',
      confirmLabel: 'Apagar elogio',
      cancelLabel: 'Manter',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(kudoRepositoryProvider).delete(teamId, kudo.id);
      onChanged();
    } on ApiException catch (e) {
      if (context.mounted) {
        showAppSnackBar(context, e.message, tone: AppTone.danger);
      }
    }
  }
}
