import 'package:flutter/material.dart';

import '../../core/theme/app_icons.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_status_colors.dart';

/// Um aviso dentro da página: erro de formulário, alguém que não pode no dia,
/// versão nova disponível.
///
/// **Existe porque havia seis desenhos para a mesma coisa.** Faixa com barra
/// lateral no erro de formulário e na indisponibilidade, bloco lavanda na
/// atualização, caixa tingida própria nos convites, bloco colorido no resumo da
/// escalação. Cada um com raio, folga e tipografia seus — e a pessoa não tinha
/// como saber que eram o mesmo tipo de recado.
///
/// **Sem barra lateral.** A barra de cor encostada num cartão arredondado é o
/// enfeite mais reconhecível de interface montada com peça pronta, e aqui ela
/// não dizia nada que o fundo tingido e o ícone já não dissessem.
///
/// A cor sai de [AppTone]: escolher o tom é escolher o significado.
class AppNotice extends StatelessWidget {
  const AppNotice({
    super.key,
    this.message,
    this.title,
    this.tone = AppTone.info,
    this.icon,
    this.action,
    this.liveRegion = false,
    this.margin,
  });

  /// Nulo só com [title]: a pergunta que se basta ("Você confirma presença?").
  final String? message;
  final String? title;
  final AppTone tone;

  /// Nulo usa o ícone do tom.
  final IconData? icon;

  /// Uma ação curta à direita ("Atualizar"). Botão de texto, nunca cheio: o
  /// aviso não é a ação principal da tela.
  final Widget? action;

  /// Anuncia o aviso ao leitor de tela quando ele aparece. Ligado nos erros:
  /// sem isso, quem toca em "Entrar" com a senha errada não ouve resposta.
  final bool liveRegion;

  final EdgeInsetsGeometry? margin;

  static IconData _iconFor(AppTone tone) => switch (tone) {
        AppTone.danger => AppIcons.warningCircle,
        AppTone.warning => AppIcons.warning,
        AppTone.success => AppIcons.checkCircle,
        AppTone.info ||
        AppTone.neutral ||
        AppTone.primary =>
          AppIcons.info,
      };

  /// Abaixo desta largura a ação vai para baixo do texto.
  static const double _stackBelow = 480;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette =
        AppStatusColors.of(context).resolve(tone, theme.colorScheme);
    final dark = theme.brightness == Brightness.dark;

    return Semantics(
      liveRegion: liveRegion,
      container: true,
      child: Container(
        margin: margin,
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          action == null ? AppSpacing.lg : AppSpacing.sm,
          AppSpacing.md,
        ),
        // O tom aguado com um fio, e não o bloco cheio: dois avisos seguidos
        // (presença e troca) pesavam mais que a própria escala.
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            palette.container.withValues(alpha: 0.55),
            theme.colorScheme.surfaceContainerLowest,
          ),
          border: Border.all(color: palette.foreground.withValues(alpha: 0.2)),
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
        // Estreito, a ação desce para baixo do texto: ao lado dele, um botão
        // comprido ("Ver em Ministério de Louvor", "Tirar de todas as
        // funções") espremia a frase numa coluna de uma palavra por linha.
        child: LayoutBuilder(
          builder: (context, constraints) {
            // No meio da primeira linha do texto, qualquer que seja a letra.
            final first = title == null
                ? theme.textTheme.bodyMedium!
                : theme.textTheme.titleSmall!;
            final icone = SizedBox(
              height: MediaQuery.textScalerOf(context).scale(first.fontSize!) *
                  (first.height ?? 1.3),
              child: Icon(
                icon ?? _iconFor(tone),
                size: 20,
                color: palette.foreground,
              ),
            );
            final textos = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: palette.onContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (message != null) const SizedBox(height: 2),
                ],
                if (message != null)
                  Text(
                    message!,
                    style: (title == null
                            ? theme.textTheme.bodyMedium
                            : theme.textTheme.bodySmall)
                        ?.copyWith(color: palette.onContainer),
                  ),
              ],
            );
            final acao = action == null
                ? null
                : TextButtonTheme(
                    data: TextButtonThemeData(
                      style: TextButton.styleFrom(
                        foregroundColor: palette.onContainer,
                        // Branco sobre o tom, como o botão em relevo na
                        // página: tingido, ele parecia desligado.
                        backgroundColor: dark
                            ? palette.onContainer.withValues(alpha: 0.14)
                            : theme.colorScheme.surfaceContainerLowest,
                        minimumSize:
                            const Size(0, AppSpacing.compactButtonHeight),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusXs),
                        ),
                      ).copyWith(
                        // O fio separa o branco do aviso claro, e o anel de
                        // foco do tema se perdia ao trocar o estilo aqui.
                        side: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.focused)
                              ? BorderSide(color: palette.onContainer, width: 2)
                              : BorderSide(
                                  color: palette.foreground
                                      .withValues(alpha: 0.35),
                                ),
                        ),
                      ),
                    ),
                    child: action!,
                  );

            if (acao != null && constraints.maxWidth < _stackBelow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      icone,
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: textos),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Padding(
                    padding: const EdgeInsets.only(left: 20 + AppSpacing.md),
                    child: acao,
                  ),
                ],
              );
            }

            return Row(
              crossAxisAlignment: action == null
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                icone,
                const SizedBox(width: AppSpacing.md),
                Expanded(child: textos),
                if (acao != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  acao,
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
