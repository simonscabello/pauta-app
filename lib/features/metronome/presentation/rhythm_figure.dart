import 'package:flutter/material.dart';

import '../../../core/metronome/metronome_config.dart';

/// Uma figura rítmica: quantas notas, quantas barras de ligação, pontuada,
/// tercina ou com bandeirola.
@immutable
class RhythmFigure {
  const RhythmFigure({
    required this.notes,
    this.beams = 0,
    this.dotted = false,
    this.tuplet = false,
  });

  final int notes;

  /// Barras (colcheia 1, semicolcheia 2). Com uma nota só, viram bandeirolas.
  final int beams;
  final bool dotted;
  final bool tuplet;

  @override
  bool operator ==(Object other) =>
      other is RhythmFigure &&
      other.notes == notes &&
      other.beams == beams &&
      other.dotted == dotted &&
      other.tuplet == tuplet;

  @override
  int get hashCode => Object.hash(notes, beams, dotted, tuplet);
}

/// A figura de cada subdivisão, pela unidade de tempo do compasso: semínima
/// nos simples, semínima pontuada em 6/8 e 12/8, colcheia em 7/8.
RhythmFigure rhythmFigureFor(Meter meter, int subdivision) {
  final compound = meter.subdivisions.containsKey(6);
  final eighths = !meter.subdivisions.containsKey(3);
  if (subdivision <= 1) {
    return RhythmFigure(notes: 1, beams: eighths ? 1 : 0, dotted: compound);
  }
  final beams = compound
      ? (subdivision >= 6 ? 2 : 1)
      : eighths
          ? 2
          : (subdivision >= 4 ? 2 : 1);
  return RhythmFigure(
    notes: subdivision,
    beams: beams,
    tuplet: !compound && !eighths && subdivision == 3,
  );
}

/// Desenha a figura na cor do texto em volta. Sem fonte de partitura: o traço
/// fica nítido em qualquer tamanho e segue o tema.
class RhythmFigureView extends StatelessWidget {
  const RhythmFigureView(this.figure, {super.key, this.height = 34, this.color});

  final RhythmFigure figure;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scale = height / _RhythmPainter.unitHeight;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(_RhythmPainter.widthOf(figure) * scale, height),
        painter: _RhythmPainter(
          figure,
          color ?? DefaultTextStyle.of(context).style.color ?? Colors.black,
        ),
      ),
    );
  }
}

class _RhythmPainter extends CustomPainter {
  _RhythmPainter(this.figure, this.color);

  final RhythmFigure figure;
  final Color color;

  // Coordenadas numa caixa de 42 de altura; o canvas escala.
  static const unitHeight = 42.0;
  static const _headY = 36.0;
  static const _rx = 5.2;
  static const _ry = 3.8;
  static const _stemLength = 25.0;
  static const _stemWidth = 1.6;
  static const _beamHeight = 4.0;
  static const _beamGap = 2.6;

  static double _spacing(int notes) => switch (notes) {
        <= 2 => 20,
        3 => 16,
        4 => 14,
        _ => 11,
      };

  static double widthOf(RhythmFigure f) {
    var w = (f.notes - 1) * _spacing(f.notes) + 2 * _rx + 2;
    if (f.notes == 1 && f.beams > 0) w += 8;
    if (f.dotted) w += 7;
    return w;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.height / unitHeight;
    canvas.scale(scale);
    final paint = Paint()..color = color;
    final spacing = _spacing(figure.notes);
    const top = _headY - _stemLength;

    for (var i = 0; i < figure.notes; i++) {
      final x = _rx + 1 + i * spacing;
      canvas.save();
      canvas.translate(x, _headY);
      canvas.rotate(-0.38);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 2 * _rx, height: 2 * _ry),
        paint,
      );
      canvas.restore();
      canvas.drawRect(
        Rect.fromLTWH(x + _rx - 1.3, top, _stemWidth, _stemLength),
        paint,
      );
    }

    const firstStem = _rx + 1 + _rx - 1.3;
    if (figure.notes > 1) {
      final lastStem = firstStem + (figure.notes - 1) * spacing + _stemWidth;
      for (var b = 0; b < figure.beams; b++) {
        canvas.drawRect(
          Rect.fromLTRB(
            firstStem,
            top + b * (_beamHeight + _beamGap),
            lastStem,
            top + b * (_beamHeight + _beamGap) + _beamHeight,
          ),
          paint,
        );
      }
    } else {
      // Bandeirolas da nota sozinha.
      for (var b = 0; b < figure.beams; b++) {
        final y = top + b * 6.5;
        const x = firstStem + _stemWidth;
        canvas.drawPath(
          Path()
            ..moveTo(x - 0.2, y)
            ..cubicTo(x + 1, y + 6, x + 8, y + 8, x + 6.5, y + 16)
            ..cubicTo(x + 7, y + 10, x + 2, y + 8, x - 0.2, y + 6)
            ..close(),
          paint,
        );
      }
    }

    if (figure.dotted) {
      canvas.drawCircle(const Offset(2 * _rx + 6, _headY - 1), 1.8, paint);
    }

    if (figure.tuplet) {
      final text = TextPainter(
        text: TextSpan(
          text: '3',
          style: TextStyle(
            color: color,
            fontFamily: 'Nunito',
            fontSize: 10,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final center = (_rx + 1 + (_rx + 1 + (figure.notes - 1) * spacing)) / 2 +
          _rx - 1.3;
      text.paint(canvas, Offset(center - text.width / 2, top - 11));
    }
  }

  @override
  bool shouldRepaint(_RhythmPainter old) =>
      old.figure != figure || old.color != color;
}
