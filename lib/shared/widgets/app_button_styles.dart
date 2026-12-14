import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';

/// Botões do tamanho da ação.
///
/// O tema dá a todo botão preenchido 52px de altura — é o peso certo para o
/// botão que salva um formulário, e o errado para "Adicionar ao culto" dentro
/// de uma linha da faixa de sugestões, ou "Convidar" ao lado de um nome.
/// Ali cada ação de linha pesava como a ação da tela.
///
/// [compact] e [compactText] ficam com 40px desenhados; a área de toque
/// continua com 48, que o Material acrescenta em volta.
abstract final class AppButtonStyles {
  /// Para `FilledButton` dentro de linha ou cartão.
  static final ButtonStyle compact = FilledButton.styleFrom(
    minimumSize: const Size(0, AppSpacing.compactButtonHeight),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    shape: _compactShape,
  );

  /// Para `TextButton` dentro de linha ou cartão.
  static final ButtonStyle compactText = TextButton.styleFrom(
    minimumSize: const Size(0, AppSpacing.compactButtonHeight),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    shape: _compactShape,
  );

  /// `TextButton` destrutivo (excluir, desativar, sair sem salvar): o
  /// botão em relevo do tema com o texto e o fio em vermelho.
  static ButtonStyle dangerText(ColorScheme scheme) => TextButton.styleFrom(
        foregroundColor: scheme.error,
      ).copyWith(
        side: _exceptFocus(
          BorderSide(color: scheme.error.withValues(alpha: 0.4)),
        ),
      );

  /// `TextButton` sem o relevo do tema: sem caixa, sem fio e sem sombra.
  /// Para o botão que já está sobre uma cor própria (o aviso, o cobalto do
  /// desbloqueio), que dá o fundo por cima disto.
  static final ButtonStyle flat = ButtonStyle(
    backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
    elevation: const WidgetStatePropertyAll(0),
    side: _exceptFocus(BorderSide.none),
  );

  /// A ação de menor peso (12/2026): só o texto em cobalto — o "Editar" do
  /// cabeçalho de seção, o "Ver mais", os links das telas de entrada, o
  /// "Agora não". A área de toque continua com 48.
  static final ButtonStyle link = flat.merge(
    TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
    ),
  );

  /// [side] fora do foco; no foco, `null` deixa passar o anel do tema.
  static WidgetStateProperty<BorderSide?> _exceptFocus(BorderSide side) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused) ? null : side,
      );

  /// O canto do botão grande na mesma proporção: com o raio de 14 num botão
  /// de 40, o compacto virava pílula e parecia de outra família.
  static final _compactShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
  );
}
