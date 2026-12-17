import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_elevation.dart';
import '../../../core/theme/app_spacing.dart';

/// A peça que flutua sobre a letra (12/2026): a barra de Tom, Rolagem, Click
/// e Opções, e os painéis que ela abre no lugar dela.
class ReaderFloatingSurface extends StatelessWidget {
  const ReaderFloatingSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppSpacing.radiusLg);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.raised(scheme),
        borderRadius: radius,
        border: Border.all(color: AppColors.raisedEdge(scheme)),
        boxShadow: AppElevation.floating(scheme),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Um botão da barra flutuante: o ícone em cima, o nome embaixo.
///
/// Sem [onPressed] desenha só o conteúdo, para quem já traz o toque (o
/// `PopupMenuButton` das Opções).
class ReaderBarItem extends StatelessWidget {
  const ReaderBarItem({
    super.key,
    required this.icon,
    required this.label,
    this.semanticsLabel,
    this.tooltip,
    this.onPressed,
    this.background,
    this.foreground,
  });

  final IconData icon;
  final String label;
  final String? semanticsLabel;
  final String? tooltip;
  final VoidCallback? onPressed;
  final Color? background;
  final Color? foreground;

  static final radius = BorderRadius.circular(AppSpacing.radiusMd);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = foreground ?? theme.colorScheme.onSurface;
    Widget item = ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: 64,
        minHeight: AppSpacing.touchTarget,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              semanticsLabel: semanticsLabel,
              style: theme.textTheme.labelMedium?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
    if (onPressed != null) {
      item = Material(
        color: background ?? Colors.transparent,
        borderRadius: radius,
        // O click acende sem transição: a tela acompanha o som, não o atrasa.
        animationDuration: Duration.zero,
        child: Semantics(
          button: true,
          child: InkWell(borderRadius: radius, onTap: onPressed, child: item),
        ),
      );
    }
    return tooltip == null ? item : Tooltip(message: tooltip, child: item);
  }
}
