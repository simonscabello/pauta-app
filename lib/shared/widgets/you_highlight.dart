import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_spacing.dart';
import '../../features/events/domain/event_models.dart';
import '../../features/team/domain/position_visuals.dart';
import 'position_icon.dart';

/// Destaque de "onde eu apareço".
///
/// Chip de uma linha em lima com tinta: é a única informação pessoal da
/// escala, e precisa saltar sem virar um bloco gordo. Lima é o sinal de "você
/// está aqui" em todo o app — o dia seu na agenda, o bloco da data e esta
/// pílula.
///
/// Recebe as **funções**, não um texto pronto: o rótulo "VOCÊ:" é montado aqui.
class YouHighlight extends StatelessWidget {
  const YouHighlight({
    super.key,
    required this.positionNames,
    this.background,
    this.foreground,
  });

  /// Funções em que a pessoa está escalada nesta escala.
  ///
  /// Cada função leva o seu ícone no lugar da estrela — "você canta e toca
  /// baixo" fica visível antes de ler o texto: microfone e baixo. Ícones
  /// repetidos (vocal e back vocal) aparecem uma vez; com mais de três
  /// diferentes, ou sem função, volta a estrela.
  final List<String> positionNames;

  /// A tinta do chip, quando ele não está sobre um cartão comum.
  ///
  /// A manchete da agenda é violeta escuro, e ali o `primaryContainer` do tema
  /// claro (lavanda) sobre o violeta produz duas manchas da mesma família sem
  /// contraste entre si. Sobre superfície escura o chip vira **claro sobre
  /// escuro**, que é o mesmo gesto lido ao contrário.
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = foreground ?? AppColors.brandInk;
    final icons = <Object, String>{
      for (final name in positionNames) PositionVisuals.icon(name): name,
    };

    final Widget marker = icons.isEmpty || icons.length > 3
        ? Icon(AppIcons.starFill, size: 15, color: ink)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, name) in icons.values.indexed) ...[
                if (i > 0) const SizedBox(width: 4),
                PositionIcon(name, size: 13, color: ink),
              ],
            ],
          );

    // O rótulo na tela é curto ("VOCÊ: Bateria") porque cabe numa linha de
    // cartão. Para quem ouve, a frase inteira: é a única informação pessoal da
    // escala, e "VOCÊ dois pontos bateria" não é como se diz isso.
    return Semantics(
      label: positionNames.isEmpty
          ? null
          : positionNames.length == 1
              ? 'Você está escalado em ${positionNames.first}'
              : 'Você está escalado em ${positionNames.join(' e ')}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: background ?? AppColors.brandLime,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            marker,
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                youAssignmentLabel(positionNames) ?? '',
                // Duas linhas antes de cortar: com fonte grande, "Vocal,
                // Baixo" virava "Vocal, B…" — e a função cortada é a
                // informação que a pílula existe para dar.
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
