import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/section_header.dart';

/// A cor da pastilha do ícone num atalho da Home.
enum ShortcutTone {
  /// Lima: o que pede providência agora (Avisos).
  action,

  /// Cobalto claro: o que é seu e muda (escalas, músicas, disponibilidade).
  primary,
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
    this.badgeTone = ShortcutTone.action,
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

  /// O número no selo. Nulo ou zero: sem selo.
  final int? badge;

  /// Lima só no que espera uma resposta sua; contagem que é notícia (músicas
  /// novas, elogios) fica no azul suave. Com oito selos lima na tela, nenhum
  /// dizia nada.
  final ShortcutTone badgeTone;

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
        ? _CountBadge(count: count, tone: badgeTone)
        : dot
            ? const _LimeDot()
            : null;

    final name = Text(
      title,
      style: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: highlighted ? scheme.primary : null,
      ),
      // Duas linhas, e não reticências: "Minha disponibilidade" cortada em
      // "Minha disponibi…" não se lê.
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );

    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Uma palavra só não tem onde quebrar: com a fonte aumentada ela
        // encolhe até caber, em vez de virar "Rascunho/s".
        if (title.contains(' '))
          name
        else
          FittedBox(fit: BoxFit.scaleDown, child: name),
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
                  texts,
                ],
              ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count, required this.tone});

  final int count;
  final ShortcutTone tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (tone) {
      ShortcutTone.action => (AppColors.brandLime, AppColors.brandInk),
      ShortcutTone.primary => (
          scheme.primaryContainer,
          scheme.onPrimaryContainer,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Text(
        '$count',
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: foreground,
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

/// Um grupo de atalhos com o seu título ("Liderança", "Minha participação").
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: title),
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
