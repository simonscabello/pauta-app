import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/metronome/metronome_config.dart';
import 'package:louvor_app/features/metronome/presentation/rhythm_figure.dart';

/// A figura de cada subdivisão segue a unidade de tempo do compasso: errar
/// aqui desenha colcheia onde a equipe conta semínima pontuada.
void main() {
  test('compasso simples: semínima, colcheias, tercina e semicolcheias', () {
    final m = meterOf('4/4');
    expect(rhythmFigureFor(m, 1), const RhythmFigure(notes: 1));
    expect(rhythmFigureFor(m, 2), const RhythmFigure(notes: 2, beams: 1));
    expect(
      rhythmFigureFor(m, 3),
      const RhythmFigure(notes: 3, beams: 1, tuplet: true),
    );
    expect(rhythmFigureFor(m, 4), const RhythmFigure(notes: 4, beams: 2));
  });

  test('6/8 e 12/8: semínima pontuada, três colcheias, seis semicolcheias', () {
    for (final sig in ['6/8', '12/8']) {
      final m = meterOf(sig);
      expect(rhythmFigureFor(m, 1), const RhythmFigure(notes: 1, dotted: true));
      expect(rhythmFigureFor(m, 3), const RhythmFigure(notes: 3, beams: 1));
      expect(rhythmFigureFor(m, 6), const RhythmFigure(notes: 6, beams: 2));
    }
  });

  test('7/8: colcheia com bandeirola e duas semicolcheias', () {
    final m = meterOf('7/8');
    expect(rhythmFigureFor(m, 1), const RhythmFigure(notes: 1, beams: 1));
    expect(rhythmFigureFor(m, 2), const RhythmFigure(notes: 2, beams: 2));
  });
}
