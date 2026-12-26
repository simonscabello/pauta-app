import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../features/team/domain/position_visuals.dart';

/// Icone da funcao (violao, bateria, mesa de som).
///
/// Usa [FaIcon] e nao [Icon]: os glifos do Font Awesome nao sao quadrados, e o
/// [Icon] os encaixa a forca numa caixa `size x size` -- "sliders", que e bem
/// mais largo que alto, sai deformado.
class PositionIcon extends StatelessWidget {
  const PositionIcon(
    this.name, {
    super.key,
    this.category,
    this.size = 18,
    this.color,
  });

  final String name;

  /// `VOCAL`, `INSTRUMENT` ou `TECH`. Ausente no detalhe da escala, onde o
  /// backend so devolve o nome da funcao.
  final String? category;

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return FaIcon(
      PositionVisuals.icon(name, category: category),
      size: size,
      color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }
}

/// A função da pessoa, num selo lima: o que é seu (a Início e a escala).
class PositionChip extends StatelessWidget {
  const PositionChip({super.key, required this.name, this.compact = false});

  final String name;

  /// Com menos folga: na manchete da Home, três selos cabem numa linha.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.sm : AppSpacing.md,
        vertical: compact ? AppSpacing.xs : AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: AppColors.brandLime,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PositionIcon(name, size: 14, color: AppColors.brandInk),
          SizedBox(width: compact ? AppSpacing.xs : AppSpacing.sm),
          Flexible(
            child: Text(
              name,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppColors.brandInk,
                    fontWeight: FontWeight.w700,
                  ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
