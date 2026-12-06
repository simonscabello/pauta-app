import 'dart:js_interop';

import 'metronome_config.dart';

/// `window.pautaMetronome`, o motor de Web Audio de `web/pauta-web.js`.
/// Ausente (script velho no cache, navegador sem Web Audio) vira "não há".
@JS('pautaMetronome')
external _Engine? get _engine;

extension type _Engine(JSObject _) implements JSObject {
  external JSBoolean supported();
  external void prime();
  external void configure(
    JSNumber bpm,
    JSNumber beats,
    JSNumber subdivision,
    JSArray<JSNumber> accents,
    JSNumber countIn,
    JSNumber sound,
    JSNumber mainVol,
    JSNumber accentVol,
  );
  external JSPromise<JSBoolean> play(
    JSFunction onBeat,
    JSFunction onInterrupted,
  );
  external void stop(JSBoolean reset);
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

/// Vale na hora, tocando ou não.
Future<void> configure(MetronomeConfig c) async => _engine?.configure(
      c.bpm.toJS,
      c.beats.toJS,
      c.subdivision.toJS,
      [for (final s in c.accents) s.toJS].toJS,
      c.countIn.toJS,
      c.sound.toJS,
      c.mainVol.toJS,
      c.accentVol.toJS,
    );

Future<bool> play(
  void Function(int beat, int count) onBeat,
  void Function() onInterrupted,
) async {
  final engine = _engine;
  if (engine == null) return false;
  try {
    final started = await engine
        .play(
          // Um `pauta-web.js` antigo no cache manda só o tempo.
          ((JSNumber beat, JSNumber? count) =>
              onBeat(beat.toDartInt, count?.toDartInt ?? 0)).toJS,
          onInterrupted.toJS,
        )
        .toDart;
    return started.toDart;
  } catch (_) {
    return false; // o navegador recusou o som
  }
}

/// [reset] volta ao primeiro tempo (e à contagem); sem ele é a pausa.
Future<void> stop({bool reset = true}) async => _engine?.stop(reset.toJS);

/// O navegador não deixa escolher a saída: vale a do sistema.
Future<List<String>> outputs() async => const [];

Future<void> setOutput(String? name) async {}
