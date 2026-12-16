import 'package:flutter/material.dart';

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
    this.valueChild,
    this.valueBelow = false,
    this.hint,
    this.highlight = false,
    this.status,
    this.onTap,
  }) : assert(!valueBelow || (hint == null && status == null));

  final String label;

  /// O valor. Com `\n`, uma linha por item (um culto por linha).
  final String value;
  final IconData icon;

  /// No lugar do texto do valor, quando ele não é texto (os selos das funções
  /// na escala). [value] continua sendo o que o leitor de tela lê.
  final Widget? valueChild;

  /// O valor numa linha própria, embaixo do rótulo e alinhado à direita, com
  /// a largura inteira do cartão (12/2026): os selos das funções, na coluna
  /// estreita ao lado do rótulo, caíam um embaixo do outro.
  final bool valueBelow;

  /// Linha de apoio embaixo do valor ("equipe: G", "domingo").
  final String? hint;

  /// O fato que mais importa a quem toca (sua função, o tom desta escala):
  /// valor e ícone em cobalto.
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
  const AppFactList({super.key, required this.facts, this.header});

  final List<AppFact> facts;

  /// O que vem antes dos fatos, no mesmo cartão (a data da escala): um bloco
  /// só, em vez de um cartão de título e outro de fatos (12/2026).
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: header,
            ),
            Divider(
              height: 1,
              thickness: 1,
              color: theme.colorScheme.outlineVariant,
            ),
          ],
          for (var i = 0; i < facts.length; i++) ...[
            // De borda a borda, como o fio abaixo do cabeçalho: recuado até o
            // rótulo, o fio parecia cortado ao lado do ícone (12/2026).
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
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

  static const iconSize = 22.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (fact.valueBelow) return _buildBelow(context);
    final multiline =
        fact.value.contains('\n') || fact.hint != null || fact.status != null;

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
          // Só o traço, sem o quadrado de cor atrás (12/2026): com a página
          // em cartões, o quadrado era uma caixa dentro da caixa.
          Padding(
            padding: EdgeInsets.only(top: multiline ? 2 : 0),
            child: Icon(
              fact.icon,
              size: iconSize,
              color: fact.highlight ? scheme.primary : scheme.onSurface,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: 2,
            child: Padding(
              padding: EdgeInsets.only(top: multiline ? 2 : 0),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (fact.valueChild case final child?)
                  Semantics(
                    label: fact.value,
                    child: ExcludeSemantics(child: child),
                  )
                else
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
                  FactStatusBadge(
                    label: fact.status!,
                    tappable: fact.onTap != null,
                  ),
                ],
              ],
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

  Widget _buildBelow(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = fact.highlight ? scheme.primary : scheme.onSurface;
    final value = fact.valueChild ??
        Text(
          fact.value,
          textAlign: TextAlign.end,
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700, color: color),
        );

    final row = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(fact.icon, size: iconSize, color: color),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  fact.label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          // Recuado até o rótulo: a coluna de texto do cartão.
          Padding(
            padding: const EdgeInsets.only(left: iconSize + AppSpacing.md),
            child: Semantics(
              label: fact.value,
              child: ExcludeSemantics(child: value),
            ),
          ),
        ],
      ),
    );
    if (fact.onTap == null) return row;
    return InkWell(onTap: fact.onTap, child: row);
  }
}

/// "✓ Confirmado ⌄": a resposta já dada, em verde; a seta diz que muda.
class FactStatusBadge extends StatelessWidget {
  const FactStatusBadge({
    super.key,
    required this.label,
    required this.tappable,
  });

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
