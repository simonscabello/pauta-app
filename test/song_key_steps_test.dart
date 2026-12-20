import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/features/songs/presentation/reader_capo.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('o −/+ guardado volta só sobre o mesmo tom combinado', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await SongKeySteps.write(prefs, 's1', 'D', -2);
    expect(SongKeySteps.read(prefs, 's1', 'D'), -2);
    // Quem lidera mudou o tom: o ajuste pessoal não vale mais.
    expect(SongKeySteps.read(prefs, 's1', 'F'), isNull);
    expect(SongKeySteps.read(prefs, 's2', 'D'), isNull);

    await SongKeySteps.write(prefs, 's1', 'D', null);
    expect(SongKeySteps.read(prefs, 's1', 'D'), isNull);

    await SongKeySteps.write(prefs, 's1', null, 3);
    expect(SongKeySteps.read(prefs, 's1', null), 3);
  });
}
