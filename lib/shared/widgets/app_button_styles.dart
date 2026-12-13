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
  /// Para `FilledButton` e `FilledButton.tonal` dentro de linha ou cartão.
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

  /// `TextButton` destrutivo (excluir, desativar, sair sem salvar): texto
  /// vermelho sobre o vermelho-claro. Na caixa azul suave do tema, o
  /// vermelho parecia engano.
  static ButtonStyle dangerText(ColorScheme scheme) => TextButton.styleFrom(
        foregroundColor: scheme.error,
        backgroundColor: scheme.errorContainer,
      );

  /// O canto do botão grande na mesma proporção: com o raio de 14 num botão
  /// de 40, o compacto virava pílula e parecia de outra família.
  static final _compactShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
  );
}
