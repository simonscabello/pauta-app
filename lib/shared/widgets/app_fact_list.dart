import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_status_colors.dart';
import 'app_card.dart';

/// Um fato de [AppFactList]: rótulo à esquerda, valor em destaque à direita.
class AppFact {
  const AppFact({
    required this.label,
    required this.value,
    required this.icon,
    this.moreIcons = const [],
    this.hint,
    this.highlight = false,
    this.status,
    this.onTap,
  });

  final String label;

  /// O valor. Com `\n`, uma linha por item (um culto por linha).
  final String value;
  final IconData icon;

  /// Os ícones depois do primeiro ("Vocal · Baixo"): o quadrado vira uma
  /// pílula com todos, lado a lado, separados por uma barra fina.
  final List<IconData> moreIcons;

  /// Linha de apoio embaixo do valor ("equipe: G", "domingo").
  final String? hint;

  /// O fato que mais importa a quem toca (sua função, o tom desta escala):
  /// valor em cobalto e ícone na lima, a cor do que é seu.
  final bool highlight;

  /// Uma resposta já dada sobre este fato ("Confirmado"), num selo verde
  /// embaixo do valor: o que já está resolvido não ganha uma faixa própria.
  final String? status;

  /// Toque na linha (mudar a resposta do [status]).
  final VoidCallback? onTap;
}

/// Os fatos que respondem à primeira pergunta de uma tela, um por linha.
///
/// O cabeçalho das telas de detalhe: a escala (Cultos · Ensaio · Sua função),
/// a música (Tom · Tipo · Andamento), a música dentro da escala e o evento da
/// equipe (Data · Horário).
///
/// **Linhas, e não colunas.** Isto já foi uma faixa de colunas iguais
/// separadas por fios (`AppFactsStrip`), e ela falhava justamente no que mais
/// importa: cada fato tinha um terço da largura, então "Vocal · Teclado"
/// quebrava em duas linhas, "Culto da Terceira Idade" encolhia até virar
/// letra miúda e o "10:45" do ensaio flutuava no meio de uma coluna vazia.
/// Para caber, ela trocava ícone por nada e encolhia texto, e cada escala
/// saía com um desenho diferente. Numa linha o valor tem a largura toda: o
/// rótulo fica à esquerda, o valor à direita, e o que for comprido quebra
/// dentro do próprio lado — nada encolhe e nada vira reticências.
class AppFactList extends StatelessWidget {
  const AppFactList({super.key, required this.facts});

  final List<AppFact> facts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < facts.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: AppSpacing.lg + _FactRow.badgeSize + AppSpacing.md,
                color: theme.colorScheme.outlineVariant,
              ),
            _FactRow(fact: facts[i]),
          ],
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.fact});

  final AppFact fact;

  static const badgeSize = 36.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final multiline =
        fact.value.contains('\n') || fact.hint != null || fact.status != null;

    final iconColor = fact.highlight ? AppColors.brandInk : scheme.primary;
    final valueStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      color: fact.highlight ? scheme.primary : scheme.onSurface,
    );

    final row = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        // Valor de uma linha: tudo no meio. Valor de várias linhas (dois
        // cultos): ícone e rótulo ficam na altura da primeira, que é onde o
        // olho começa a ler.
        crossAxisAlignment:
            multiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          // Quadrado na cor da marca, nunca no neutro: o bege do
          // `surfaceContainerHigh` sumia contra o cartão (visto num celular em
          // 12/2026). O que é seu vai na lima, como na manchete da Início.
          Container(
            constraints: const BoxConstraints(
              minWidth: badgeSize,
              minHeight: badgeSize,
            ),
            padding: fact.moreIcons.isEmpty
                ? null
                : const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fact.highlight
                  ? AppColors.brandLime
                  : scheme.primaryContainer,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, icon)
                    in [fact.icon, ...fact.moreIcons].indexed) ...[
                  if (i > 0)
                    Container(
                      width: 1,
                      height: 16,
                      margin: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs + 2,
                      ),
                      color: iconColor.withValues(alpha: 0.25),
                    ),
                  Icon(icon, size: 20, color: iconColor),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: 2,
            child: Padding(
              padding: EdgeInsets.only(top: multiline ? 8 : 0),
              child: Text(
                fact.label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: 3,
            child: Padding(
              padding: EdgeInsets.only(top: multiline ? 6 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final line in fact.value.split('\n'))
                    Text(line, textAlign: TextAlign.end, style: valueStyle),
                  if (fact.hint != null)
                    Text(
                      fact.hint!,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  if (fact.status != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    _StatusBadge(label: fact.status!, tappable: fact.onTap != null),
                  ],
                ],
              ),
            ),
          ),
          // Tocável sem selo (o selo já traz a sua seta): a seta diz que abre.
          if (fact.onTap != null && fact.status == null) ...[
            const SizedBox(width: AppSpacing.xs),
            Icon(AppIcons.caretRight, size: 18, color: scheme.onSurfaceVariant),
          ],
        ],
      ),
    );
    if (fact.onTap == null) return row;
    return InkWell(onTap: fact.onTap, child: row);
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.tappable});

  final String label;
  final bool tappable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = AppStatusColors.of(context).success.foreground;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(AppIcons.checkCircleFill, size: 16, color: color),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (tappable)
          Icon(AppIcons.caretDown, size: 18, color: color),
      ],
    );
  }
}
