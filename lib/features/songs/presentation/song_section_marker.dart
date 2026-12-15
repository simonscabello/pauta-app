import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

/// A letra ou a faixa de números que abre um trecho da lista.
///
/// Discreto de propósito: letra pequena em maiúscula, na cor do texto de apoio,
/// e um fio que corre até a borda. Sem fundo tingido e sem barra — o marcador
/// existe para o olho saber onde está enquanto rola, não para ser lido. Uma
/// faixa colorida a cada dez linhas seria mais visível que as próprias músicas.
class SongSectionMarker extends StatelessWidget {
  const SongSectionMarker({
    super.key,
    required this.label,
    required this.first,
  });

  final String label;

  /// O primeiro não leva folga acima: ele encosta na barra de filtros.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        first ? AppSpacing.sm : AppSpacing.lg,
        AppSpacing.screenPadding,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.sectionLabel(scheme),
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Divider(height: 1, color: scheme.outlineVariant),
          ),
        ],
      ),
    );
  }
}
