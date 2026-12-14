import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/metronome/metronome.dart';
import '../../../core/metronome/metronome_prefs.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../shared/widgets/app_button_styles.dart';
import '../../../shared/widgets/app_feedback.dart';

/// Uma parte do grupo da faixa de baixo do leitor (click, velocidade,
/// rolar): sem caixa nem canto próprios — o canto é o do grupo, e o
/// preenchimento de uma parte vai até o fio da vizinha.
final readerBarPart = AppButtonStyles.flat.copyWith(
  shape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
);

/// O click da música, a primeira parte do grupo da faixa de baixo do leitor:
/// o BPM no botão e, tocando, o número do tempo que soa, com o primeiro aceso
/// na cor forte.
///
/// Uma instância por música (o leitor passa a chave): trocar de música ou
/// sair do leitor para o click, e o andamento novo entra no próximo toque.
/// Toca com o ritmo que esta pessoa escolheu para a música (subdivisão,
/// contagem, acentos) e o som do aparelho, ajustados na folha do metrônomo.
/// Onde não há motor (Android 7, navegador sem Web Audio) não ocupa lugar.
class ClickButton extends ConsumerStatefulWidget {
  const ClickButton({
    super.key,
    required this.songId,
    required this.bpm,
    this.timeSignature,
  });

  final String songId;
  final int bpm;
  final String? timeSignature;

  @override
  ConsumerState<ClickButton> createState() => _ClickButtonState();
}

class _ClickButtonState extends ConsumerState<ClickButton> {
  late final Metronome _metronome;

  @override
  void initState() {
    super.initState();
    _metronome = ref.read(metronomeProvider);
  }

  String get _track => 'song:${widget.songId}';

  Future<void> _toggle() async {
    if (_metronome.playing) return _metronome.stop();
    _metronome.prime(); // dentro do toque, antes de qualquer `await` (Safari)
    await _metronome.load(
      _track,
      ref
          .read(metronomePrefsProvider)
          .forSong(widget.songId, widget.bpm, widget.timeSignature),
    );
    if (!mounted) return;
    final ok = await _metronome.play();
    // Trocou de música enquanto o som ligava: o `dispose` chegou antes.
    if (!mounted) return _metronome.stop();
    if (ok) return;
    showAppSnackBar(
      context,
      'O aparelho não liberou o som agora. Há uma ligação em andamento?',
    );
  }

  @override
  void dispose() {
    if (_metronome.track == _track) _metronome.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!(ref.watch(metronomeSupportedProvider).valueOrNull ?? false)) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: _metronome,
      builder: (context, _) => ValueListenableBuilder<int>(
        valueListenable: _metronome.beat,
        builder: (context, beat, _) {
          final playing = _metronome.playing && _metronome.track == _track;
          // Na contagem de entrada o botão mostra quantos tempos faltam.
          final left = _metronome.count.value;
          final first = beat == 0 && left == 0;
          return Tooltip(
            message: playing ? 'Parar o click' : 'Tocar o click',
            child: TextButton.icon(
              // Acende sem transição: a tela acompanha o som, não o atrasa.
              style: !playing
                  ? readerBarPart
                  : TextButton.styleFrom(
                      animationDuration: Duration.zero,
                      // O primeiro tempo em lima, como o pulso do metrônomo.
                      // Os outros em cobalto cheio: parado, é a parte sem
                      // caixa do grupo.
                      backgroundColor:
                          first ? AppColors.brandLime : scheme.primary,
                      foregroundColor:
                          first ? AppColors.brandInk : scheme.onPrimary,
                    ).merge(readerBarPart),
              onPressed: _toggle,
              icon: Icon(
                playing ? AppIcons.stop : AppIcons.musicNote,
              ),
              // Largura fixa: trocar "72" por "3" não mexe no resto da faixa.
              label: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 28),
                child: Text(
                  !playing
                      ? '${widget.bpm}'
                      : left > 0
                          ? '$left'
                          : beat < 0
                              ? '·'
                              : '${beat + 1}',
                  textAlign: TextAlign.center,
                  semanticsLabel: 'Click a ${widget.bpm} bpm',
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
