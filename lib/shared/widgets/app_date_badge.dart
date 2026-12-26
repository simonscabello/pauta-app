import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// O bloco de data que abre uma linha de agenda: dia da semana, número e
/// mês.
///
/// **Existe para a lista ser varrida, não lida.** A data por extenso
/// ("Domingo, 13 de setembro") continua sendo o título da linha e é o que
/// identifica a escala; mas quem rola uma agenda de trinta datas procura um
/// número, e um número dentro de uma frase obriga a ler a frase inteira. O
/// bloco põe esse número numa coluna fixa, sempre no mesmo lugar — é a mesma
/// razão de as folhinhas de parede existirem.
///
/// **O mês voltou em 12/2026** ([month]). Ele tinha saído porque repetia o
/// cabeçalho de um grupo por mês; sem esse cabeçalho, a linha da escala
/// escrevia "Domingo, dezembro" ao lado do bloco para dizer o mês, e a frase
/// não fazia sentido para quem lia. Com o mês no bloco, a data inteira fica
/// num lugar só e a linha fica livre para o horário.
///
/// O número é tabular: numa coluna, "1" e "20" precisam ocupar a mesma
/// largura, senão a pilha de blocos desalinha e a coluna deixa de parecer uma
/// coluna.
class AppDateBadge extends StatelessWidget {
  const AppDateBadge({
    super.key,
    required this.weekday,
    required this.day,
    this.month,
    this.tone = DateBadgeTone.normal,
    this.semanticsLabel,
  });

  /// "DOM", "QUI" — já em caixa alta (ver `formatEventBadgeWeekday`).
  final String weekday;

  /// "13" — o número do dia.
  final String day;

  /// "DEZ" — o mês, embaixo do número. Nulo: o bloco tem só duas linhas.
  final String? month;

  final DateBadgeTone tone;

  /// O que o leitor de tela anuncia no lugar de "DOM 13".
  ///
  /// A data por extenso vem escrita ao lado, então o padrão é **calar**: sem
  /// isto, cada linha da agenda era anunciada como "D O M, treze, Domingo 13
  /// de setembro".
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final (background, foreground, dayColor) = switch (tone) {
      DateBadgeTone.normal => (
          AppColors.sunken(scheme),
          scheme.onSurfaceVariant,
          scheme.onSurface,
        ),
      // Lima com tinta: o mesmo sinal do dia seu no calendário e da pílula
      // "VOCÊ". Lima nunca vai como texto sobre o papel, só como fundo.
      DateBadgeTone.primary => (
          AppColors.brandLime,
          AppColors.brandInk,
          AppColors.brandInk,
        ),
      // Data em aberto é uma proposta, não um compromisso: o bloco fica no
      // preenchimento discreto e o número perde o peso cheio, para a linha
      // não competir com as escalas que já existem.
      DateBadgeTone.muted => (
          scheme.surfaceContainerLow,
          scheme.onSurfaceVariant,
          scheme.onSurfaceVariant,
        ),
    };

    final badge = Container(
      // Largura fixa: é o que faz os títulos de todas as linhas começarem na
      // mesma coluna. Sem ela, "3" e "27" empurrariam o texto para lugares
      // diferentes e a lista perderia o prumo.
      width: 54,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      // Com a fonte do celular no máximo, o "27" era cortado e virava "2".
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              weekday,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: theme.textTheme.labelMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            Text(
              day,
              maxLines: 1,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: dayColor,
                fontWeight: tone == DateBadgeTone.muted
                    ? FontWeight.w600
                    : FontWeight.w700,
                fontFeatures: AppTypography.tabular,
                height: 1.1,
              ),
            ),
            if (month case final m?)
              Text(
                m,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
          ],
        ),
      ),
    );

    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: badge,
    );
  }
}

/// Quanto o bloco pesa na linha.
enum DateBadgeTone {
  /// O padrão: escala marcada.
  normal,

  /// Lima — a escala em que você está.
  primary,

  /// Apagado: proposta, data ainda sem escala.
  muted,
}
