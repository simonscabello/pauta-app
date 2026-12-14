import 'package:flutter/material.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_brand_mark.dart';
import '../../../shared/widgets/app_button_styles.dart';
import '../../../shared/widgets/app_submit_button.dart';
import 'splash_frame.dart';

/// As peças do login e do cadastro (12/2026).
///
/// As duas telas empilhavam o logotipo à esquerda, um título grande, campos
/// com o rótulo dentro e três links em faixa azul de largura inteira sob o
/// botão: tudo do mesmo peso, e no escuro as faixas pareciam botões colados
/// uns nos outros. Agora o logotipo e o slogan ficam no centro, o rótulo vai
/// em cima do campo, os links são texto e o botão principal é o único cheio.

/// O link das telas de entrada: texto, sem o relevo que o tema dá ao
/// `TextButton`, e com a mesma altura de toque.
final authLinkStyle = AppButtonStyles.link;

/// O logotipo e o slogan no centro e, à esquerda, o título da tela.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: AppWordmark(fontSize: 34)),
        const SizedBox(height: AppSpacing.sm),
        Text(
          SplashFrame.defaultSubtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.xxxl),
        Text(title, style: theme.textTheme.headlineSmall),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle!,
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

/// O botão principal das telas de entrada, com a seta depois do rótulo.
class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    super.key,
    required this.label,
    required this.loadingLabel,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final String loadingLabel;
  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => AppSubmitButton(
        label: label,
        loadingLabel: loadingLabel,
        loading: loading,
        trailingIcon: AppIcons.arrowRight,
        onPressed: onPressed,
      );
}

/// A troca entre entrar e criar conta, depois de uma linha fina:
/// "Ainda não tem conta? **Cadastre-se**".
class AuthSwitchPrompt extends StatelessWidget {
  const AuthSwitchPrompt({
    super.key,
    required this.question,
    required this.action,
    required this.onPressed,
  });

  final String question;
  final String action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.xl),
        const Divider(height: 1),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(question, style: theme.textTheme.bodyMedium),
            TextButton(
              style: authLinkStyle,
              onPressed: onPressed,
              child: Text(
                action,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
