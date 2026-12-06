import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// O click do leitor, tocado pelo motor nativo do Android
/// (`android/.../MetronomeEngine.kt`, que veio do pauta-metronomo).
///
/// O tempo é contado em amostras no lado nativo; aqui só vão comandos e o
/// tempo que soa, para a tela acender. Onde não há motor (Web, Android 7,
/// testes) o canal não responde e [supported] diz que não: o botão não
/// aparece, sem `kIsWeb` na tela.
class Metronome extends ChangeNotifier {
  Metronome() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'beat' && playing) {
        beat.value = (call.arguments as List).cast<int>().first;
      }
      if (call.method == 'interrupted') _stopped();
    });
  }

  static const _channel = MethodChannel('pauta/metronome');

  bool playing = false;

  /// O tempo soando agora (0 = primeiro), ou -1 parado.
  final beat = ValueNotifier<int>(-1);

  Future<bool>? _supported;

  Future<bool> supported() => _supported ??= _ask();

  static Future<bool> _ask() async {
    try {
      return await _channel.invokeMethod<bool>('supported') ?? false;
    } catch (_) {
      return false; // sem motor: Web, testes
    }
  }

  /// Para e carrega o andamento. O BPM conta os tempos de [timeSignature]
  /// (ver [meter]).
  Future<void> load(int bpm, String? timeSignature) async {
    await stop();
    final (beats, subdivision) = meter(timeSignature);
    await _channel.invokeMethod('set', {
      'bpm': bpm,
      'beats': beats,
      'subdivision': subdivision,
    });
  }

  /// Devolve false se o Android negou o áudio (ex.: ligação em andamento).
  Future<bool> play() async {
    playing = await _channel.invokeMethod<bool>('play') ?? false;
    notifyListeners();
    return playing;
  }

  Future<void> stop() async {
    if (!playing) return;
    await _channel.invokeMethod('stop');
    _stopped();
  }

  void _stopped() {
    playing = false;
    beat.value = -1;
    notifyListeners();
  }

  @override
  void dispose() {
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
