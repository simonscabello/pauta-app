import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_elevation.dart';
import 'app_spacing.dart';
import 'app_status_colors.dart';
import 'app_typography.dart';

class AppTheme {
  const AppTheme._();

  /// Empacotada em assets/fonts (ver pubspec). Nao ha download em runtime:
  /// a tipografia precisa estar correta ja no primeiro frame, mesmo offline.
  static const String fontFamily = AppTypography.fontFamily;

  static ThemeData get light =>
      _withScaledIcons(_build(AppColors.lightScheme(), AppStatusColors.light));
  static ThemeData get dark =>
      _withScaledIcons(_build(AppColors.darkScheme(), AppStatusColors.dark));

  /// Ícone cresce com a fonte do sistema, como o texto ao lado dele: com a
  /// letra em 160% e o ícone parado, a função ("microfone") e o atalho viravam
  /// detalhe miúdo. Feito sobre o tema pronto para manter a cor que o
  /// `ThemeData` já resolveu para cada brilho.
  static ThemeData _withScaledIcons(ThemeData theme) => theme.copyWith(
        iconTheme: theme.iconTheme.copyWith(applyTextScaling: true),
        primaryIconTheme:
            theme.primaryIconTheme.copyWith(applyTextScaling: true),
      );

  static ThemeData _build(ColorScheme scheme, AppStatusColors status) {
    // A escala inteira vem de `AppTypography`, e não da do Material com
    // remendos por cima. Antes eram treze `copyWith` sobre `material2021()`
    // ajustando peso e cor mas herdando tamanho e espacejamento — ou seja, a
    // voz continuava sendo a do Material.
    final textTheme = AppTypography.textTheme(scheme);

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [status],
      // Tambem no ThemeData: widgets que nao passam pelo textTheme (tooltip,
      // menus do sistema) herdam a familia daqui.
      fontFamily: fontFamily,
      fontFamilyFallback: AppTypography.fallback,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme,
      // Foco visível para quem navega por teclado, teclado externo ou controle
      // adaptativo. O padrão do Flutter é um preto translúcido, que some no
      // tema escuro -- e foco invisível é o mesmo que não ter foco.
      focusColor: scheme.primary.withValues(alpha: 0.18),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        // Fio no lugar de sombra. A barra tem a cor da página, então sem
        // separação o conteúdo simplesmente **sumia por baixo dela** ao rolar:
        // não havia nem borda nem sombra dizendo onde a barra termina. Com
        // `scrolledUnderElevation` a linha só apareceria depois de rolar, e a
        // fronteira do cabeçalho não deveria depender de o usuário ter rolado.
        // O fio também sobrevive a "reduzir transparência" do sistema, que
        // apaga tinta de superfície.
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        shape: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        titleTextStyle: textTheme.titleLarge,
        // Sem a seta, o título começa na margem da página; com ela, em 72,
        // como sempre foi. As ações terminam na mesma margem, à direita.
        titleSpacing: AppSpacing.screenPadding,
        leadingWidth: AppSpacing.touchTarget,
        actionsPadding: const EdgeInsets.only(right: AppSpacing.md),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          // O mesmo raio do `AppCard`: os dois desenham "um cartão", e raios
          // diferentes faziam a mesma coisa parecer duas.
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
      ),
      inputDecorationTheme: InputDecorationTheme(
        // O campo tem o branco dos botões e das opções em relevo (12/2026):
        // o `surfaceContainerLow` era quase a cor da página, e o formulário
        // parecia ter ficado para trás dos botões.
        filled: true,
        fillColor: AppColors.raised(scheme),
        // A ajuda e o erro quebram a linha em vez de terminar em reticências.
        helperMaxLines: 3,
        errorMaxLines: 3,
        helperStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        // Campo mais alto: 12 de folga vertical dava um campo de ~44px, mais
        // baixo que o botão logo abaixo dele no mesmo formulário. Campo e botão
        // encostados com alturas diferentes é o detalhe que faz um formulário
        // parecer montado em vez de desenhado.
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
      ),
      // A hierarquia dos botões, de cima para baixo (12/2026):
      //
      //   primária    `FilledButton`   cobalto cheio — uma por tela
      //   secundária  `TextButton`     em relevo: branco sobre o papel, fio
      //                                azulado, texto cobalto
      //   terciária   `TextButton` com `AppButtonStyles.link` — só o texto
      //               (cabeçalho de seção, "Ver mais", links)
      //   destrutiva  `AppButtonStyles.dangerText`, e só onde já houve
      //               confirmação
      //
      // **Não use `FilledButton.tonal`**: o tema do `FilledButton` vale para
      // as duas variantes, e o tonal sai cobalto cheio, como o principal.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // Só altura mínima. `Size.fromHeight` significa largura infinita, e
          // isso quebrava qualquer botão preenchido dentro de uma Row -- era o
          // motivo de "Copiar convite" não aparecer na tela de convites.
          // Nos formulários a largura total continua vindo do
          // `CrossAxisAlignment.stretch` do FormScaffold.
          minimumSize: const Size(0, AppSpacing.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          // Cobalto com texto branco nos dois temas (12/2026). No escuro o
          // `primary` é o azul claro, e o botão principal com texto escuro
          // parecia apagado; o cobalto é a cor da marca, a do "Entrar".
          backgroundColor: AppColors.brandCobalt,
          foregroundColor: Colors.white,
          // O cobalto aguado, e não o cinza: sobre o papel, o cinza do
          // Material virava uma mancha encardida.
          disabledBackgroundColor: AppColors.disabledFill(scheme),
          disabledForegroundColor: AppColors.disabledText(scheme),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          textStyle: textTheme.labelLarge,
        ).copyWith(side: _focusRing(scheme.onSurface)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, AppSpacing.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          textStyle: textTheme.labelLarge,
        ).copyWith(
          side: _focusRing(
            scheme.primary,
            otherwise: BorderSide(color: scheme.outline),
          ),
        ),
      ),
      // **O botão secundário fica em relevo** (12/2026). Já foi só texto
      // (parecia link), a caixa neutra (sumia no fundo) e o azul suave (toda
      // ação parecia escolhida). Branco com fio e sombra é objeto que se toca,
      // e o cobalto cheio continua sendo só da ação principal.
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, AppSpacing.touchTarget),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          backgroundColor: AppColors.raised(scheme),
          disabledBackgroundColor:
              AppColors.raised(scheme).withValues(alpha: 0.5),
          shadowColor: AppColors.raisedShadow(scheme),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          textStyle: textTheme.labelLarge,
        ).copyWith(
          elevation: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? 0
                : AppElevation.touchableElevation,
          ),
          side: _focusRing(
            scheme.primary,
            otherwise: BorderSide(color: AppColors.raisedEdge(scheme)),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        // O mesmo cobalto do botão cheio: os dois são a ação principal.
        backgroundColor: AppColors.brandCobalt,
        foregroundColor: Colors.white,
        // O botão flutuante é uma das poucas coisas que **de fato** flutua, e
        // por isso continua sendo uma das poucas com sombra.
        elevation: 3,
        focusElevation: 3,
        hoverElevation: 5,
        highlightElevation: 1,
        extendedTextStyle: textTheme.labelLarge,
        // O raio de controle, como todo botão: a pílula fazia o flutuante
        // parecer de outra família ao lado do "Salvar" e do "Publicar".
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: scheme.surfaceContainerLowest,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      // **Chip em relevo, e o escolhido em cobalto com o visto em lima**
      // (12/2026). O azul suave para todas as opções fazia "Sem ensaio /
      // Véspera" parecerem todas escolhidas. A letra diz o papel: tinta na
      // opção, branco na escolhida.
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? AppColors.brandCobalt
                : AppColors.raisedEdge(scheme),
          ),
        ),
        color: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return AppColors.disabledFill(scheme);
          }
          return states.contains(WidgetState.selected)
              ? AppColors.brandCobalt
              : AppColors.raised(scheme);
        }),
        elevation: AppElevation.touchableElevation,
        pressElevation: AppElevation.touchableElevation,
        shadowColor: AppColors.raisedShadow(scheme),
        selectedShadowColor: AppColors.raisedShadow(scheme),
        surfaceTintColor: Colors.transparent,
        checkmarkColor: AppColors.brandLime,
        // O "x" do tema escolhido: cobalto sobre cobalto sumia.
        deleteIconColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : scheme.primary,
        ),
        iconTheme: IconThemeData(color: scheme.primary, size: 18),
        // A cor por estado vai na **cor**, e não no estilo: o chip junta o
        // estilo do tema com o do widget e só resolve o estado da cor.
        labelStyle: textTheme.labelMedium!.copyWith(
          fontWeight: FontWeight.w600,
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? AppColors.disabledText(scheme)
                : states.contains(WidgetState.selected)
                    ? Colors.white
                    : scheme.onSurface,
          ),
        ),
        // Mais alto que o padrão: o chip do ensaio tinha uns 28px e ficava
        // apertado ao lado do campo de 52.
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm + 2,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(shape),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        // `radiusXl`, como a folha: os dois cobrem a tela, e o que cobre a tela
        // tem o canto mais aberto da escala. Um diálogo com o raio do cartão
        // parece um cartão que escapou da lista.
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        space: 1,
        thickness: 1,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          // O ícone tem 20-24px; sem piso, a área tocável ficava do tamanho
          // dele. Quem usa o app está com o instrumento na mão.
          minimumSize: const Size(
            AppSpacing.touchTarget,
            AppSpacing.touchTarget,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
        ).copyWith(side: _focusRing(scheme.primary)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xs,
        ),
        // Piso de altura mesmo em `dense`, que é onde as linhas encolhiam para
        // ~40 e escapavam do dedo.
        minVerticalPadding: AppSpacing.sm,
        minTileHeight: AppSpacing.touchTarget,
        titleTextStyle: textTheme.titleSmall,
        subtitleTextStyle: textTheme.bodySmall,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: scheme.shadow,
        labelTextStyle: WidgetStatePropertyAll(textTheme.bodyMedium),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
      ),
      // As folhas (adicionar culto, editar função, abrir a cifra) herdavam o
      // padrão do Material: cantos e cor diferentes dos cartões da mesma tela.
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: true,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusXl),
          ),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
      ),
      // Desligado, o interruptor fica em relevo como as outras peças
      // (12/2026): trilho branco com o fio azulado e a bolinha num cobalto
      // aguado (3:1 contra o trilho), no lugar do bege e do chumbo. Ligado,
      // é o cobalto cheio.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return null;
          return states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : Color.alphaBlend(
                  scheme.primary.withValues(alpha: 0.7),
                  AppColors.raised(scheme),
                );
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return null;
          return states.contains(WidgetState.selected)
              ? scheme.primary
              : AppColors.raised(scheme);
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return null;
          return states.contains(WidgetState.selected)
              ? Colors.transparent
              : AppColors.raisedEdge(scheme);
        }),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        textStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.24),
        selectionHandleColor: scheme.primary,
      ),
    );
  }
}

/// O anel de foco dos botões: 2px quando o foco é de teclado (WCAG 2.4.7).
///
/// O `focusColor` sozinho só clareava o fundo — num botão cheio, e no tema
/// escuro, a diferença não se via, e quem navega pelo Tab não sabia onde
/// estava. O anel aparece só no foco, e some no toque e no mouse.
WidgetStateProperty<BorderSide?> _focusRing(
  Color color, {
  BorderSide? otherwise,
}) {
  return WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.focused)
        ? BorderSide(color: color, width: 2)
        : otherwise,
  );
}
