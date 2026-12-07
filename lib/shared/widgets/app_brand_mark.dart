import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// A marca como ícone: o ladrilho cobalto com a nota branca.
///
/// É o ícone do aparelho em miniatura, e por isso não segue o tema: no escuro
/// ele continua cobalto com a nota branca, como na tela de início. Aparece
/// onde o logotipo inteiro não cabe — a barra lateral recolhida e o tour.
class AppBrandMark extends StatelessWidget {
  const AppBrandMark({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Pauta',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.brandCobalt,
          borderRadius: BorderRadius.circular(size * 0.22),
        ),
        // 0,76 do lado: a nota ocupa um terço do raio, como no ícone
        // (`RAIO_ICONE` em tools/generate_brand_assets.py).
        child: AppBrandGlyph(size: size * 0.76, color: Colors.white),
      ),
    );
  }
}

/// A nota da marca — a mínima caligráfica que é o p de "pauta".
///
/// **É um PNG branco tingido na hora**, gerado por
/// `tools/generate_brand_assets.py` a partir da mesma geometria dos ícones e
/// do boot da Web. A marca tem uma cor só, então um arquivo serve a todos os
/// fundos: cobalto no papel, lima na abertura, branco no ladrilho.
///
/// O desenho ocupa o quadrado de 100 unidades do design **sem recentrar**: o
/// [AppWordmark] alinha a nota ao texto pelas medidas desse quadrado.
class AppBrandGlyph extends StatelessWidget {
  const AppBrandGlyph({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/branding/pauta_glyph.png',
      width: size,
      height: size,
      color: color,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
      // Decorativa em todo lugar: quem a envolve já diz "Pauta" ao leitor de
      // tela.
      excludeFromSemantics: true,
    );
  }
}

/// O logotipo: "pauta" em minúsculas, com a nota no lugar do p.
///
/// As medidas vêm do quadro de design, em fração do corpo [fontSize]: o
/// quadrado da nota tem 1,3208 corpos e desce 0,5957 abaixo da linha de base;
/// a margem de -0,3 encosta o desenho no começo e a de -0,31 traz o "a" para
/// junto da cabeça da nota. É posição calculada, e não `Text.rich`, porque a
/// abertura anima a nota e o resto do nome em separado
/// ([decorateGlyph], [decorateText]).
///
/// O nome não acompanha a escala de fonte do aparelho: é desenho, e a nota não
/// cresceria junto.
class AppWordmark extends StatelessWidget {
  const AppWordmark({
    super.key,
    required this.fontSize,
    this.glyphColor,
    this.textColor,
    this.decorateGlyph,
    this.decorateText,
  });

  final double fontSize;

  /// A nota; por padrão o `primary` do tema.
  final Color? glyphColor;

  /// O "auta"; por padrão o `onSurface` do tema.
  final Color? textColor;

  final Widget Function(Widget glyph)? decorateGlyph;
  final Widget Function(Widget text)? decorateText;

  static const double _box = 1.3208;
  static const double _below = 0.5957;
  static const double _left = 0.3;
  static const double _right = 0.31;

  /// Onde a haste termina, em fração do quadrado da nota (83 + meia haste).
  static const double _stemEnd = 0.88;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final f = fontSize;
    final style = TextStyle(
      fontFamily: AppTypography.brandFontFamily,
      fontSize: f,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.035 * f,
      height: 1.0,
      color: textColor ?? scheme.onSurface,
    );
    final painter = TextPainter(
      text: TextSpan(text: 'auta', style: style),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
    )..layout();
    final baseline =
        painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final textWidth = painter.width;
    final textHeight = painter.height;
    painter.dispose();

    final box = _box * f;
    final glyphTop = baseline - (_box - _below) * f;
    final textLeft = box - (_left + _right) * f;

    Widget glyph =
        AppBrandGlyph(size: box, color: glyphColor ?? scheme.primary);
    Widget text = Text(
      'auta',
      style: style,
      textScaler: TextScaler.noScaling,
      maxLines: 1,
      softWrap: false,
    );
    if (decorateGlyph != null) glyph = decorateGlyph!(glyph);
    if (decorateText != null) text = decorateText!(text);

    return Semantics(
      label: 'Pauta',
      excludeSemantics: true,
      child: SizedBox(
        width: textLeft + textWidth,
        height: math.max(textHeight, glyphTop + _stemEnd * box),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -_left * f,
              top: glyphTop,
              width: box,
              height: box,
              child: glyph,
            ),
            Positioned(left: textLeft, top: 0, child: text),
          ],
        ),
      ),
    );
  }
}

/// O logotipo no tamanho de cabeçalho: formulários e barra lateral aberta.
class AppBrandLockup extends StatelessWidget {
  const AppBrandLockup({super.key});

  @override
  Widget build(BuildContext context) => const AppWordmark(fontSize: 26);
}
