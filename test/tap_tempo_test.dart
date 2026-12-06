import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/metronome/tap_tempo.dart';

void main() {
  test('média dos toques, com reinício após inatividade', () {
    final tap = TapTempo();
    var t = DateTime(2026);
    expect(tap.tap(t), isNull);
    // toques irregulares em torno de 500 ms: a média segura a oscilação
    for (final ms in [520, 480, 510, 490]) {
      t = t.add(Duration(milliseconds: ms));
      expect(tap.tap(t), closeTo(120, 5));
    }
    expect(tap.tap(t), isNotNull);
    t = t.add(const Duration(seconds: 3));
    expect(tap.tap(t), isNull);
    expect(tap.tap(t.add(const Duration(milliseconds: 750))), 80);
  });
}
