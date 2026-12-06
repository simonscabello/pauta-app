import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../storage/shared_preferences_provider.dart';
import 'metronome_config.dart';

/// O que o metrônomo guarda no aparelho: o som (timbre, volumes, saída), o
/// ritmo que a pessoa escolheu para cada música (subdivisão, contagem e
/// acentos) e o metrônomo livre. BPM e compasso da música são da equipe e
/// vêm do servidor.
///
/// Sem armazenamento (testes, navegador sem `localStorage`) tudo vale só para
/// esta sessão; preferência que não gravou não interrompe ninguém.
class MetronomePrefs {
  MetronomePrefs(this._prefs);

  final SharedPreferences? _prefs;

  static const _soundKey = 'metronome_sound';
  static const _mainVolKey = 'metronome_main_vol';
  static const _accentVolKey = 'metronome_accent_vol';
  static const _outputKey = 'metronome_output';
  static const _freeKey = 'metronome_free';
  static String _songKey(String songId) => 'metronome_song_$songId';

  int get sound =>
      (_prefs?.getInt(_soundKey) ?? 0).clamp(0, soundNames.length - 1);
  double get mainVol => (_prefs?.getDouble(_mainVolKey) ??
          MetronomeConfig.defaultMainVol)
      .clamp(0.0, 1.0);
  double get accentVol => (_prefs?.getDouble(_accentVolKey) ??
          MetronomeConfig.defaultAccentVol)
      .clamp(0.0, 1.0);

  /// null = a saída que o Android escolher.
  String? get output => _prefs?.getString(_outputKey);

  Future<void> saveSound(MetronomeConfig c) => _write((p) async {
        await p.setInt(_soundKey, c.sound);
        await p.setDouble(_mainVolKey, c.mainVol);
        await p.setDouble(_accentVolKey, c.accentVol);
      });

  Future<void> saveOutput(String? name) => _write(
        (p) => name == null ? p.remove(_outputKey) : p.setString(_outputKey, name),
      );

  /// O click de uma música: BPM e compasso dela, o ritmo que esta pessoa
  /// escolheu e o som do aparelho.
  MetronomeConfig forSong(String songId, int bpm, String? timeSignature) =>
      _build(bpm, timeSignature, _read(_songKey(songId)));

  Future<void> saveSongRhythm(String songId, MetronomeConfig c) =>
      _save(_songKey(songId), c);

  /// O metrônomo livre como ficou da última vez.
  (MetronomeConfig, String signature) get free {
    final rhythm = _read(_freeKey);
    final json = _json(_freeKey);
    final signature = timeSignatures.contains(json?['signature'])
        ? json!['signature'] as String
        : '4/4';
    final bpm = json?['bpm'] is int ? json!['bpm'] as int : 120;
    return (_build(bpm, signature, rhythm), signature);
  }

  Future<void> saveFree(MetronomeConfig c, String signature) =>
      _save(_freeKey, c, extra: {'bpm': c.bpm, 'signature': signature});

  MetronomeConfig _build(int bpm, String? timeSignature, Rhythm rhythm) {
    final meter = meterOf(timeSignature);
    final (subdivision, countIn, accents) = rhythm.resolve(meter);
    return MetronomeConfig(
      bpm: bpm.clamp(MetronomeConfig.minBpm, MetronomeConfig.maxBpm),
      beats: meter.beats,
      subdivision: subdivision,
      accents: accents,
      countIn: countIn,
      sound: sound,
      mainVol: mainVol,
      accentVol: accentVol,
    );
  }

  Map<String, dynamic>? _json(String key) {
    final raw = _prefs?.getString(key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null; // gravado por outra versão: volta ao padrão
    }
  }

  Rhythm _read(String key) {
    final json = _json(key);
    return json == null ? const Rhythm() : Rhythm.fromJson(json);
  }

  Future<void> _save(
    String key,
    MetronomeConfig c, {
    Map<String, dynamic> extra = const {},
  }) {
    final rhythm = Rhythm(
      subdivision: c.subdivision,
      countIn: c.countIn,
      accents: c.accents,
    );
    return _write(
      (p) => p.setString(key, jsonEncode({...rhythm.toJson(), ...extra})),
    );
  }

  Future<void> _write(Future<void> Function(SharedPreferences) write) async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      await write(prefs);
    } catch (_) {
      // Preferência que não gravou vale só para esta sessão.
    }
  }
}

final metronomePrefsProvider = Provider<MetronomePrefs>((ref) {
  SharedPreferences? prefs;
  try {
    prefs = ref.watch(sharedPreferencesProvider);
  } catch (_) {
    prefs = null;
  }
  return MetronomePrefs(prefs);
});
