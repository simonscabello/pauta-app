import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_spacing.dart';
import 'app_card.dart';

/// A manchete: o bloco cobalto que abre a Home.
///
/// A casca mora aqui; o conteúdo é de quem chama. Nada de decisão editorial
/// neste arquivo: ele não sabe o que é uma escala.
///
/// **O fundo é uma estampa, não um enfeite solto** (12/2026). Os desenhos de
/// [patternIcons] — na Home, os instrumentos de quem está escalado — repetem
/// em grade, do mesmo tamanho e no mesmo ângulo, e somem antes de chegar ao
/// texto: aparecem só no lado direito, onde a rampa clareia. Antes eram duas
/// manchas de luz, que qualquer cartão de qualquer app tem.
///
/// Sobre a rampa não há borda — quem separa o bloco da página é a própria
/// diferença de tinta (ver [AppCard]).
class AppHeroCard extends StatelessWidget {
  const AppHeroCard({
    super.key,
    required this.child,
    this.onTap,
    this.patternIcons = const [AppIcons.musicNote],
    this.padding = const EdgeInsets.all(AppSpacing.xl),
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Os desenhos da estampa, alternados na grade.
  final List<IconData> patternIcons;

  /// A folga interna. Zero quando o conteúdo tem faixas de borda a borda.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AppCard(
      onTap: onTap,
      gradient: AppColors.heroGradient(scheme),
      child: CustomPaint(
        painter: _HeroPattern(patternIcons),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Uma linha fina de borda a borda, que separa as partes da manchete.
class HeroDivider extends StatelessWidget {
  const HeroDivider({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: EdgeInsets.symmetric(horizontal: indent),
      color: AppColors.onHero.withValues(alpha: 0.14),
    );
  }
}

/// A ação de uma manchete: "Ver detalhes →", "Ver escala →".
///
/// Contida e à direita, e não larga na base do cartão: um botão que atravessa a
/// manchete inteira compete com a data pelo primeiro olhar, e a data é que
/// identifica a escala. À direita ele fica no fim natural da leitura e no
/// alcance do polegar.
class HeroActionButton extends StatelessWidget {
  const HeroActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = AppIcons.arrowRight,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        // A lima da marca com texto em tinta: a cor de contraste no único
        // lugar em que ela é botão. A manchete é cobalto nos dois temas, e
        // sobre ela a lima dá 5,4:1 de forma; o texto, 13:1.
        backgroundColor: AppColors.brandLime,
        foregroundColor: AppColors.brandInk,
        // Menor que o botão principal de um formulário (52): aqui ele é a ação
        // de um cartão, não a ação da tela.
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        textStyle: theme.textTheme.labelLarge,
      ).copyWith(
        overlayColor: WidgetStatePropertyAll(
          theme.colorScheme.shadow.withValues(alpha: 0.08),
        ),
      ),
      // A seta segue o texto; `iconAlignment` é o que evita montar uma `Row`
      // à mão só para inverter a ordem.
      iconAlignment: IconAlignment.end,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}

/// A estampa da manchete: os desenhos em grade defasada, girados 15°, que
/// desbotam da direita para a esquerda até sumir antes do texto.
class _HeroPattern extends CustomPainter {
  _HeroPattern(this.icons);

  final List<IconData> icons;

  static const double _step = 40;
  static const double _size = 20;
  static const double _alpha = 0.12;

  /// Uma pintura por desenho e por degrau de opacidade: o degradê sai em seis
  /// tons, e não um `TextPainter` novo para cada um dos ~70 desenhos.
  final Map<(int, int), TextPainter> _cache = {};

  TextPainter _painter(int icon, int level) {
    return _cache.putIfAbsent((icon, level), () {
      final data = icons[icon];
      return TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(data.codePoint),
          style: TextStyle(
            fontFamily: data.fontFamily,
            package: data.fontPackage,
            fontSize: _size,
            height: 1,
            color: AppColors.onHero.withValues(alpha: _alpha * level / 6),
          ),
        ),
      )..layout();
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (icons.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    var row = 0;
    for (var y = -_step / 2; y < size.height + _step; y += _step, row++) {
      var col = 0;
      final offset = row.isOdd ? _step / 2 : 0.0;
      for (var x = -_step / 2 + offset;
          x < size.width + _step;
          x += _step, col++) {
        // Opaco do canto direito até 30% da largura, transparente a partir de
        // 75%: a data e a função, à esquerda, ficam sobre o cobalto liso.
        final t = ((x / size.width) - 0.25) / 0.45;
        final level = (t.clamp(0.0, 1.0) * 6).round();
        if (level == 0) continue;
        final painter = _painter((col + row) % icons.length, level);
        canvas
          ..save()
          ..translate(x, y)
          ..rotate(-0.26)
          ..translate(-painter.width / 2, -painter.height / 2);
        painter.paint(canvas, Offset.zero);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HeroPattern old) => !listEquals(old.icons, icons);
}
