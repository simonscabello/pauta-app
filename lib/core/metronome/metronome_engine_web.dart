import 'dart:js_interop';

/// `window.pautaMetronome`, o motor de Web Audio de `web/pauta-web.js`.
/// Ausente (script velho no cache, navegador sem Web Audio) vira "não há".
@JS('pautaMetronome')
external _Engine? get _engine;

extension type _Engine(JSObject _) implements JSObject {
  external JSBoolean supported();
  external void prime();
  external void configure(JSNumber bpm, JSNumber beats, JSNumber subdivision);
  external JSPromise<JSBoolean> play(
    JSFunction onBeat,
    JSFunction onInterrupted,
  );
  external void stop();
}

Future<bool> supported() async {
  try {
    return _engine?.supported().toDart ?? false;
  } catch (_) {
    return false;
  }
}

/// Chamado antes de qualquer `await` do toque: o Safari só libera o som
/// dentro do gesto da pessoa.
void prime() => _engine?.prime();

Future<void> configure(int bpm, int beats, int subdivision) async =>
    _engine?.configure(bpm.toJS, beats.toJS, subdivision.toJS);

Future<bool> play(
  void Function(int beat) onBeat,
  void Function() onInterrupted,
) async {
  final engine = _engine;
  if (engine == null) return false;
  try {
    final started = await engine
        .play(
          ((JSNumber beat) => onBeat(beat.toDartInt)).toJS,
          onInterrupted.toJS,
        )
        .toDart;
    return started.toDart;
  } catch (_) {
    return false; // o navegador recusou o som
  }
}

Future<void> stop() async => _engine?.stop();
