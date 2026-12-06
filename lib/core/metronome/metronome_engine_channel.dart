import 'package:flutter/services.dart';

/// O motor nativo do Android (`android/.../MetronomeEngine.kt`). Fora do
/// Android (testes, Android 7) o canal não responde e [supported] diz que não.
const _channel = MethodChannel('pauta/metronome');

void Function(int beat)? _onBeat;
void Function()? _onInterrupted;
bool _listening = false;

void _listen() {
  if (_listening) return;
  _listening = true;
  _channel.setMethodCallHandler((call) async {
    if (call.method == 'beat') {
      _onBeat?.call((call.arguments as List).cast<int>().first);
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

Future<void> configure(int bpm, int beats, int subdivision) =>
    _channel.invokeMethod('set', {
      'bpm': bpm,
      'beats': beats,
      'subdivision': subdivision,
    });

Future<bool> play(
  void Function(int beat) onBeat,
  void Function() onInterrupted,
) async {
  _onBeat = onBeat;
  _onInterrupted = onInterrupted;
  _listen();
  return await _channel.invokeMethod<bool>('play') ?? false;
}

Future<void> stop() {
  _onBeat = null;
  _onInterrupted = null;
  return _channel.invokeMethod('stop');
}
