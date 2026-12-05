import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// O desenho de quem não tem foto: um de 16, tirados da nota da marca (a
/// cabeça vazada, a haste, a pauta, o ritornelo) nas cores do Pauta.
///
/// **Cada pessoa recebe sempre o mesmo**, calculado pelo nome
/// ([indexFor]), em qualquer tela e em qualquer aparelho. Entrou no lugar da
/// inicial em 12/2026; a ideia veio dos avatares do check-in da Duotech.
///
/// Desenhado em código, num quadrado de 100: fica nítido em qualquer tamanho
/// e não tem arquivo para manter. A nota usa as medidas de
/// `tools/generate_brand_assets.py`. A lima segue a regra da marca: só sobre
/// cobalto ou marinho, ou de fundo com tinta por cima.
class BrandAvatar extends StatelessWidget {
  const BrandAvatar({super.key, required this.name, required this.size});

  final String name;
  final double size;

  /// FNV-1a de 32 bits do nome sem espaços nas pontas e em minúsculas,
  /// dobrado ao meio (o FNV espalha mal nos bits de baixo). Outro cliente que
  /// for desenhar o mesmo avatar precisa repetir esta conta.
  static int indexFor(String name) {
    var h = 0x811C9DC5;
    for (final b in utf8.encode(name.trim().toLowerCase())) {
      h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF;
    }
    return ((h >> 16) ^ (h & 0xFFFF)) % _variants.length;
  }

  /// Os nomes, na ordem do índice. Servem ao teste e a quem for reproduzir.
  static List<String> get names => [for (final v in _variants) v.name];

  @override
  Widget build(BuildContext context) {
    final variant = _variants[indexFor(name)];
    // No escuro o fundo tinta some no cartão marinho e sobra só o desenho de
    // dentro, solto: um fio claro devolve o contorno do círculo.
    final ring = variant.background == _ink &&
        Theme.of(context).brightness == Brightness.dark;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _AvatarPainter(variant, ring: ring)),
    );
  }
}

const _cobalt = AppColors.brandCobalt;
const _deep = AppColors.brandDeepCobalt;
const _ink = AppColors.brandInk;
const _soft = AppColors.brandSoft;
const _lime = AppColors.brandLime;
const _white = Color(0xFFFFFFFF);

/// O papel da partitura do site (`--paper-2`): o fundo claro que não é azul.
const _paper = Color(0xFFE9E5DC);

class _Variant {
  const _Variant(this.name, this.background, this.shapes);

  final String name;
  final Color background;
  final List<_Shape> shapes;
}

abstract class _Shape {
  const _Shape();

  void paint(Canvas canvas);
}

/// A cabeça da nota: a oval inclinada, com o furo mais inclinado que ela.
class _Head extends _Shape {
  const _Head(this.cx, this.cy, this.k, this.color, {this.hollow = false});

  final double cx;
  final double cy;
  final double k;
  final Color color;
  final bool hollow;

  static Path _oval(double rx, double ry, double degrees) {
    final rotation = Matrix4.rotationZ(degrees * math.pi / 180);
    return (Path()
          ..addOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: rx * 2,
              height: ry * 2,
            ),
          ))
        .transform(rotation.storage);
  }

  @override
  void paint(Canvas canvas) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addPath(_oval(26.5 * k, 20 * k, -20), Offset(cx, cy));
    if (hollow) path.addPath(_oval(15 * k, 7 * k, -38), Offset(cx, cy));
    canvas.drawPath(path, Paint()..color = color);
  }
}

/// Traço de ponta redonda: a haste (reta) ou o sorriso (curva).
class _Stroke extends _Shape {
  const _Stroke(this.points, this.width, this.color, {this.opacity = 1});

  /// x0, y0, x1, y1 para uma reta; x0, y0, cx, cy, x1, y1 para uma curva.
  final List<double> points;
  final double width;
  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas) {
    final p = points;
    final path = Path()..moveTo(p[0], p[1]);
    if (p.length == 4) {
      path.lineTo(p[2], p[3]);
    } else {
      path.quadraticBezierTo(p[2], p[3], p[4], p[5]);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }
}

/// A nota inteira, com o centro do desenho em [cx], [cy].
class _Note extends _Shape {
  const _Note(this.cx, this.cy, this.k, this.color);

  final double cx;
  final double cy;
  final double k;
  final Color color;

  @override
  void paint(Canvas canvas) {
    canvas
      ..save()
      ..translate(cx, cy)
      ..scale(k)
      ..translate(-50, -50.6);
    _Head(50, 34, 1, color, hollow: true).paint(canvas);
    _Stroke(const [29.2, 38, 29.2, 83], 10, color).paint(canvas);
    canvas.restore();
  }
}

List<_Shape> _eighths(Color c) => [
      _Head(34, 68, .44, c),
      _Head(64, 62, .44, c),
      _Stroke(const [44, 30, 44, 66], 6, c),
      _Stroke(const [74, 24, 74, 60], 6, c),
      _Stroke(const [44, 30, 74, 24], 9, c),
    ];

List<_Shape> _face(Color c) => [
      _Head(37, 42, .24, c),
      _Head(63, 42, .24, c),
      _Stroke(const [35, 60, 50, 73, 65, 60], 6, c),
    ];

List<_Shape> _wink(Color c) => [
      _Head(37, 43, .24, c),
      _Stroke(const [56, 45, 63, 37, 70, 45], 6, c),
      _Stroke(const [38, 61, 50, 70, 62, 61], 6, c),
    ];

List<_Shape> _sound(Color side, Color middle) => [
      _Stroke(const [32, 42, 32, 64], 9, side),
      _Stroke(const [50, 28, 50, 72], 9, middle),
      _Stroke(const [68, 36, 68, 60], 9, side),
    ];

/// A ordem importa: [BrandAvatar.indexFor] aponta para ela, e trocar ou
/// tirar um desenho muda o de todo mundo. Desenho novo entra no fim.
final _variants = <_Variant>[
  const _Variant('Nota', _cobalt, [_Note(50, 50, .62, _white)]),
  const _Variant('Nota lima', _ink, [_Note(50, 50, .62, _lime)]),
  const _Variant('Cabeça', _cobalt, [_Head(50, 50, 1.2, _lime, hollow: true)]),
  const _Variant('Cabeça clara', _soft, [
    _Head(50, 50, 1.2, _cobalt, hollow: true),
  ]),
  const _Variant('Melodia', _paper, [
    _Head(29, 64, .4, _cobalt),
    _Head(50, 50, .4, _cobalt),
    _Head(71, 36, .4, _cobalt),
  ]),
  const _Variant('Melodia lima', _deep, [
    _Head(29, 36, .4, _lime),
    _Head(50, 50, .4, _lime),
    _Head(71, 64, .4, _lime),
  ]),
  _Variant('Colcheias', _ink, _eighths(_lime)),
  _Variant('Colcheias brancas', _cobalt, _eighths(_white)),
  _Variant('Rosto', _lime, _face(_ink)),
  _Variant('Rosto claro', _soft, _face(_cobalt)),
  _Variant('Piscada', _cobalt, _wink(_white)),
  _Variant('Piscada lima', _ink, _wink(_lime)),
  const _Variant('Pauta', _paper, [
    _Stroke([12, 36, 88, 36], 3, _cobalt, opacity: .45),
    _Stroke([12, 50, 88, 50], 3, _cobalt, opacity: .45),
    _Stroke([12, 64, 88, 64], 3, _cobalt, opacity: .45),
    _Head(56, 57, .5, _cobalt),
  ]),
  const _Variant('Ritornelo', _ink, [
    _Stroke([36, 30, 36, 70], 10, _white),
    _Stroke([52, 30, 52, 70], 4, _white),
    _Head(66, 41, .18, _white),
    _Head(66, 59, .18, _white),
  ]),
  _Variant('Som', _deep, _sound(_white, _lime)),
  _Variant('Som tinta', _lime, _sound(_ink, _ink)),
];

class _AvatarPainter extends CustomPainter {
  const _AvatarPainter(this.variant, {this.ring = false});

  final _Variant variant;
  final bool ring;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 100, size.height / 100)
      ..clipPath(Path()..addOval(const Rect.fromLTWH(0, 0, 100, 100)))
      ..drawRect(
        const Rect.fromLTWH(0, 0, 100, 100),
        Paint()..color = variant.background,
      );
    for (final shape in variant.shapes) {
      shape.paint(canvas);
    }
    if (ring) {
      canvas.drawCircle(
        const Offset(50, 50),
        48.5,
        Paint()
          ..color = const Color(0x38FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(_AvatarPainter old) =>
      old.variant != variant || old.ring != ring;
}
