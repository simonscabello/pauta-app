import 'package:flutter/services.dart';

import 'metronome_config.dart';

/// O motor nativo do Android (`android/.../MetronomeEngine.kt`) e do iPhone
/// (`ios/Runner/MetronomeEngine.swift`). Sem motor (testes, Android 7) o canal não responde e [supported] diz que não.
const _channel = MethodChannel('pauta/metronome');

void Function(int beat, int count)? _onBeat;
void Function()? _onInterrupted;
bool _listening = false;

void _listen() {
  if (_listening) return;
  _listening = true;
  _channel.setMethodCallHandler((call) async {
    if (call.method == 'beat') {
      final [beat, count] = (call.arguments as List).cast<int>();
      _onBeat?.call(beat, count);
    }
    if (call.method == 'interrupted') _onInterrupted?.call();
  });
}

Future<bool> supported() async {
  try {
    return await _channel.invokeMethod<bool>('supported') ?? false;
  } catch (_) {
    return false;
  }
}

/// Só a Web precisa destravar o som dentro do toque.
void prime() {}

/// Vale na hora, tocando ou não. Sem motor (Android 7, testes) não faz nada.
Future<void> configure(MetronomeConfig c) => _channel.invokeMethod('set', {
      'bpm': c.bpm,
      'beats': c.beats,
      'subdivision': c.subdivision,
      'accents': c.accents,
      'countIn': c.countIn,
      'sound': c.sound,
      'mainVol': c.mainVol,
      'accentVol': c.accentVol,
    }).catchError((Object _) => null);

Future<bool> play(
  void Function(int beat, int count) onBeat,
  void Function() onInterrupted,
) async {
  _onBeat = onBeat;
  _onInterrupted = onInterrupted;
  _listen();
  return await _channel.invokeMethod<bool>('play') ?? false;
}

/// [reset] volta ao primeiro tempo (e à contagem); sem ele é a pausa.
Future<void> stop({bool reset = true}) {
  _onBeat = null;
  _onInterrupted = null;
  return _channel.invokeMethod(reset ? 'stop' : 'pause');
}

/// As saídas de áudio conectadas agora (alto-falante, P2, USB, Bluetooth).
Future<List<String>> outputs() async {
  try {
    return (await _channel.invokeMethod<List>('outputs'))?.cast<String>() ??
        const [];
  } catch (_) {
    return const [];
  }
}

/// null = a saída que o Android escolher.
Future<void> setOutput(String? name) async {
  try {
    await _channel.invokeMethod('setOutput', name);
  } catch (_) {
    // Sem motor (testes): não há saída para trocar.
  }
}
