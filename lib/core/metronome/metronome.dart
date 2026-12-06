import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'metronome_engine_channel.dart'
    if (dart.library.js_interop) 'metronome_engine_web.dart' as engine;

/// O click do leitor. Quem toca é o motor da plataforma: o nativo no Android
/// (`android/.../MetronomeEngine.kt`, que veio do pauta-metronomo) e o de Web
/// Audio no navegador e no iPhone (`web/pauta-web.js`).
///
/// Os dois contam o tempo pelo relógio do áudio; aqui só vão comandos e o
/// tempo que soa, para a tela acender. Onde não há motor (Android 7,
/// navegador sem Web Audio, testes) [supported] diz que não e o botão não
/// aparece, sem `kIsWeb` na tela.
class Metronome extends ChangeNotifier {
  bool playing = false;

  /// O tempo soando agora (0 = primeiro), ou -1 parado.
  final beat = ValueNotifier<int>(-1);

  Future<bool>? _supported;

  Future<bool> supported() => _supported ??= engine.supported();

  /// Para e carrega o andamento. O BPM conta os tempos de [timeSignature]
  /// (ver [meter]).
  Future<void> load(int bpm, String? timeSignature) async {
    if (playing) await stop();
    // Ainda dentro do toque (o botão para em vez de carregar quando toca, então
    // não há `await` antes): o Safari só libera o som no gesto da pessoa.
    engine.prime();
    final (beats, subdivision) = meter(timeSignature);
    await engine.configure(bpm, beats, subdivision);
  }

  /// Devolve false se o aparelho negou o som (ex.: ligação em andamento).
  Future<bool> play() async {
    playing = await engine.play(_onBeat, _stopped);
    notifyListeners();
    return playing;
  }

  void _onBeat(int value) {
    if (playing) beat.value = value;
  }

  Future<void> stop() async {
    if (!playing) return;
    await engine.stop();
    _stopped();
  }

  void _stopped() {
    playing = false;
    beat.value = -1;
    notifyListeners();
  }

  @override
  void dispose() {
    if (playing) engine.stop();
    beat.dispose();
    super.dispose();
  }
}

/// Tempos por compasso e clicks por tempo. Em 6/8 e 12/8 o tempo é a
/// semínima pontuada, com as três colcheias por dentro: é como a equipe conta
/// ("60 em 6/8" são dois tempos de 60), e não seis colcheias a 180.
(int beats, int subdivision) meter(String? timeSignature) =>
    switch (timeSignature) {
      '2/4' => (2, 1),
      '3/4' => (3, 1),
      '6/8' => (2, 3),
      '12/8' => (4, 3),
      _ => (4, 1),
    };

/// Os compassos que o cadastro aceita, na ordem do seletor.
const timeSignatures = ['4/4', '3/4', '2/4', '6/8', '12/8'];

/// Um só para o app: o canal tem um tratador só.
final metronomeProvider = Provider<Metronome>((ref) {
  final metronome = Metronome();
  ref.onDispose(metronome.dispose);
  return metronome;
});

final metronomeSupportedProvider = FutureProvider<bool>(
  (ref) => ref.watch(metronomeProvider).supported(),
);
