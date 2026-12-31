import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'metronome_config.dart';
import 'metronome_prefs.dart';
import 'metronome_engine_channel.dart'
    if (dart.library.js_interop) 'metronome_engine_web.dart' as engine;

export 'metronome_config.dart';

/// O click do leitor e do metrônomo livre. Quem toca é o motor da plataforma:
/// o nativo no Android (`android/.../MetronomeEngine.kt`, que veio do
/// pauta-metronomo) e no iPhone (`ios/Runner/MetronomeEngine.swift`), e o de
/// Web Audio no navegador (`web/pauta-web.js`).
///
/// Os dois contam o tempo pelo relógio do áudio; aqui só vão a configuração e
/// os comandos, e voltam o tempo que soa e a contagem, para a tela acender.
/// Onde não há motor (Android 7, navegador sem Web Audio, testes) [supported]
/// diz que não e o botão não aparece, sem `kIsWeb` na tela.
class Metronome extends ChangeNotifier {
  bool playing = false;

  /// Parado no meio do compasso, para continuar dali (metrônomo livre).
  bool paused = false;

  /// O que está carregado: `song:<id>` ou `free`. Diz à folha do metrônomo se
  /// o que toca é a música dela.
  String? track;

  MetronomeConfig config = const MetronomeConfig(
    bpm: 120,
    beats: 4,
    subdivision: 1,
    accents: [1, 0, 0, 0],
  );

  /// O tempo soando agora (0 = primeiro), ou -1 parado.
  final beat = ValueNotifier<int>(-1);

  /// Tempos de contagem que faltam, contando o que soa agora (0 = click).
  final count = ValueNotifier<int>(0);

  Future<bool>? _supported;
  bool _disposed = false;

  Future<bool> supported() => _supported ??= engine.supported();

  /// Destrava o som na Web. Chamar no toque que vai tocar, antes de qualquer
  /// `await`: o Safari só libera o som dentro do gesto da pessoa, e destravar
  /// sem tocar (só abrindo os ajustes) prenderia a sessão de som do iPhone.
  void prime() => engine.prime();

  /// Para e carrega outra coisa para tocar.
  Future<void> load(String track, MetronomeConfig config) async {
    if (playing || paused) await stop();
    this.track = track;
    await update(config);
  }

  /// Vale na hora, tocando ou não: o próximo click já sai com o ajuste.
  Future<void> update(MetronomeConfig config) {
    this.config = config;
    notifyListeners();
    return engine.configure(config);
  }

  /// Devolve false se o aparelho negou o som (ex.: ligação em andamento).
  Future<bool> play() async {
    engine.prime(); // dentro do toque, antes do `await`
    playing = await engine.play(_onBeat, _stopped);
    paused = false;
    notifyListeners();
    return playing;
  }

  void _onBeat(int value, int left) {
    if (!playing || _disposed) return;
    count.value = left;
    beat.value = value;
  }

  /// Para e volta ao primeiro tempo (e à contagem).
  Future<void> stop() async {
    if (!playing && !paused) return;
    await engine.stop();
    _stopped();
  }

  /// Para onde está; o [play] seguinte continua dali.
  Future<void> pause() async {
    if (!playing) return;
    await engine.stop(reset: false);
    _stopped();
    paused = true;
    notifyListeners();
  }

  void _stopped() {
    // O motor respondeu depois de o app desmontar tudo.
    if (_disposed) return;
    playing = false;
    paused = false;
    beat.value = -1;
    count.value = 0;
    notifyListeners();
  }

  /// As saídas de áudio que dá para escolher agora (vazio na Web).
  Future<List<String>> outputs() => engine.outputs();

  Future<void> setOutput(String? name) => engine.setOutput(name);

  @override
  void dispose() {
    _disposed = true;
    if (playing || paused) engine.stop();
    beat.dispose();
    count.dispose();
    super.dispose();
  }
}

/// Um só para o app: o canal tem um tratador só.
final metronomeProvider = Provider<Metronome>((ref) {
  final metronome = Metronome();
  // App escondido (Home, outro app, tela bloqueada): para, como a aba escondida
  // na Web e a ligação no Android, e não volta sozinho.
  final lifecycle = AppLifecycleListener(onHide: metronome.stop);
  ref.onDispose(lifecycle.dispose);
  // A saída de áudio escolhida da última vez (Android), se ainda estiver ligada.
  final output = ref.read(metronomePrefsProvider).output;
  if (output != null) metronome.setOutput(output);
  ref.onDispose(metronome.dispose);
  return metronome;
});

final metronomeSupportedProvider = FutureProvider<bool>(
  (ref) => ref.watch(metronomeProvider).supported(),
);
