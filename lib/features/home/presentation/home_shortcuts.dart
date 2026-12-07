import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_card.dart';

/// A cor da pastilha do ícone num atalho da Home.
enum ShortcutTone {
  /// Lima: o que pede providência agora (Avisos).
  action,

  /// Cobalto claro: o que é seu e muda (escalas, músicas, disponibilidade).
  primary,

  /// Neutro: o que é consulta.
  neutral,
}

/// Um atalho da Home: pastilha com o ícone, nome e no máximo uma linha curta.
///
/// **O selo lima é só para o que pede ação** (escalas a responder, sugestões a
/// responder, avisos). Sem nada pendente, nada de selo: um zero desenhado em
/// todo ladrilho ensinaria a não olhar para eles.
class HomeShortcutTile extends StatelessWidget {
  const HomeShortcutTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.tone = ShortcutTone.primary,
    this.badge,
    this.badgeSemantics,
    this.dot = false,
    this.wide = false,
    this.highlighted = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final ShortcutTone tone;

  /// O número no selo lima. Nulo ou zero: sem selo.
  final int? badge;

  /// O que o leitor de tela diz do selo ("2 escalas para responder").
  final String? badgeSemantics;

  /// Um ponto lima no lugar do número: "falta alguma coisa", sem contagem.
  final bool dot;

  /// Ocupa a linha inteira, com o texto ao lado do ícone.
  final bool wide;

  /// Fundo cobalto claro: a porta para o resto do app ("Tudo no Pauta").
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final (pillColor, iconColor) = switch (tone) {
      ShortcutTone.action => (AppColors.brandLime, AppColors.brandInk),
      ShortcutTone.primary => highlighted
          ? (scheme.surfaceContainerLowest, scheme.primary)
          : (scheme.primaryContainer, scheme.primary),
      ShortcutTone.neutral => (scheme.surfaceContainer, scheme.onSurface),
    };

    final pill = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: pillColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Icon(icon, size: 22, color: iconColor),
    );

    final count = badge ?? 0;
    final Widget? marker = count > 0
        ? _LimeBadge(count: count)
        : dot
            ? const _LimeDot()
            : null;

    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: highlighted ? scheme.primary : null,
          ),
          // Duas linhas, e não reticências: "Minha disponibilidade" cortada
          // em "Minha disponibi…" não se lê.
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (subtitle != null)
          Text(
            subtitle!,
            style: theme.textTheme.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
      ],
    );

    return Semantics(
      button: true,
      label: [title, subtitle, badgeSemantics].whereType<String>().join('. '),
      excludeSemantics: true,
      child: AppCard(
        onTap: onTap,
        color: highlighted ? scheme.primaryContainer : null,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: wide
            ? Row(
                children: [
                  pill,
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: texts),
                  if (marker != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    marker,
                  ],
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [pill, const Spacer(), if (marker != null) marker],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // O nome encosta embaixo: ladrilhos de alturas iguais com o
                  // texto em alturas diferentes liam-se como desalinho.
                  const Spacer(),
                  texts,
                ],
              ),
      ),
    );
  }
}

class _LimeBadge extends StatelessWidget {
  const _LimeBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.brandLime,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Text(
        '$count',
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppColors.brandInk,
              fontWeight: FontWeight.w800,
              fontFeatures: AppTypography.tabular,
            ),
      ),
    );
  }
}

class _LimeDot extends StatelessWidget {
  const _LimeDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(4),
      width: 10,
      height: 10,
      decoration: const BoxDecoration(
        color: AppColors.brandLime,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Um grupo de atalhos com o seu título ("LIDERANÇA", "MINHA PARTICIPAÇÃO").
///
/// Dois por linha no celular e quatro quando o espaço recebido passa de 640 —
/// a largura que chega ao bloco, e não a da janela. Um ladrilho `wide` ocupa a
/// linha inteira. Os da mesma linha têm a mesma altura.
class HomeShortcutGroup extends StatelessWidget {
  const HomeShortcutGroup({
    super.key,
    required this.title,
    required this.tiles,
  });

  final String title;
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Semantics(
            header: true,
            child: Text(
              title.toUpperCase(),
              style: AppTypography.eyebrow(context)
                  .copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final perRow = constraints.maxWidth >= 640 ? 4 : 2;
            final rows = <List<Widget>>[];
            var current = <Widget>[];
            for (final tile in tiles) {
              if (tile is HomeShortcutTile && tile.wide) {
                if (current.isNotEmpty) rows.add(current);
                rows.add([tile]);
                current = [];
                continue;
              }
              current.add(tile);
              if (current.length == perRow) {
                rows.add(current);
                current = [];
              }
            }
            if (current.isNotEmpty) rows.add(current);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var r = 0; r < rows.length; r++) ...[
                  if (r > 0) const SizedBox(height: AppSpacing.md),
                  if (rows[r].length == 1 &&
                      rows[r].first is HomeShortcutTile &&
                      (rows[r].first as HomeShortcutTile).wide)
                    rows[r].first
                  else
                    // `IntrinsicHeight` para a linha ter uma altura só; dentro
                    // de uma rolagem a altura é ilimitada e `stretch` sozinho
                    // num `Row` pediria altura infinita.
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < perRow; i++) ...[
                            if (i > 0) const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: i < rows[r].length
                                  ? rows[r][i]
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}
