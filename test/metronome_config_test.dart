import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/metronome/metronome_config.dart';
import 'package:louvor_app/core/metronome/metronome_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('cada compasso vira tempos e as subdivisões que fazem sentido', () {
    expect(meterOf('4/4').beats, 4);
    expect(meterOf(null).beats, 4);
    expect(meterOf('5/4').beats, 5);
    // 6/8 e 12/8: o tempo é a semínima pontuada, com as colcheias ligadas.
    expect(meterOf('6/8').beats, 2);
    expect(meterOf('6/8').defaultSubdivision, 3);
    expect(meterOf('12/8').beats, 4);
    expect(meterOf('12/8').subdivisions.keys, [1, 3, 6]);
    // 7/8: sete colcheias, contadas uma a uma.
    expect(meterOf('7/8').beats, 7);
    expect(meterOf('7/8').subdivisions.keys, [1, 2]);
    expect(meterOf('3/4').defaultAccents, [1, 0, 0]);
  });

  test('o ritmo guardado que não serve mais ao compasso volta ao padrão', () {
    const rhythm = Rhythm(subdivision: 4, countIn: 3, accents: [1, 2, 0, 0]);
    // A liderança trocou a música de 4/4 para 6/8.
    final (subdivision, countIn, accents) = rhythm.resolve(meterOf('6/8'));
    expect(subdivision, 3);
    expect(countIn, 0);
    expect(accents, [1, 0]);

    final (s, c, a) = rhythm.resolve(meterOf('4/4'));
    expect(s, 4);
    expect(a, [1, 2, 0, 0]);
    expect(c, 0); // 3 compassos não é uma opção
  });

  test('o aparelho guarda o ritmo por música e o som para tudo', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = MetronomePrefs(await SharedPreferences.getInstance());

    final first = prefs.forSong('s1', 72, '3/4');
    expect(first.beats, 3);
    expect(first.accents, [1, 0, 0]);
    expect(first.mainVol, MetronomeConfig.defaultMainVol);

    await prefs.saveSongRhythm(
      's1',
      first.copyWith(subdivision: 2, countIn: 2, accents: [1, 2, 0]),
    );
    await prefs.saveSound(first.copyWith(sound: 3, mainVol: 0.5));

    final again = prefs.forSong('s1', 80, '3/4');
    expect(again.bpm, 80); // o BPM vem sempre da música
    expect(again.subdivision, 2);
    expect(again.countIn, 2);
    expect(again.accents, [1, 2, 0]);
    expect(again.sound, 3);
    expect(again.mainVol, 0.5);
    // Outra música não herda o ritmo, só o som.
    final other = prefs.forSong('s2', 90, '3/4');
    expect(other.subdivision, 1);
    expect(other.accents, [1, 0, 0]);
    expect(other.sound, 3);
  });

  test('o metrônomo livre volta como ficou', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = MetronomePrefs(await SharedPreferences.getInstance());
    final (start, signature) = prefs.free;
    expect((start.bpm, signature), (120, '4/4'));

    await prefs.saveFree(
      start.copyWith(bpm: 140, beats: 7, subdivision: 2, accents: [1, 0, 0, 1, 0, 0, 0]),
      '7/8',
    );
    final (config, saved) = prefs.free;
    expect((config.bpm, saved, config.beats, config.subdivision), (140, '7/8', 7, 2));
    expect(config.accents, [1, 0, 0, 1, 0, 0, 0]);
  });

  test('sem armazenamento, vale o padrão e nada quebra', () async {
    final prefs = MetronomePrefs(null);
    await prefs.saveSongRhythm('s1', prefs.forSong('s1', 72, null));
    expect(prefs.forSong('s1', 72, null).accents, [1, 0, 0, 0]);
  });
}
