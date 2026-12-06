import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/metronome/metronome.dart';
import '../../../shared/widgets/app_feedback.dart';

/// O click da música, na faixa de baixo do leitor: o BPM no botão e, tocando,
/// o número do tempo que soa, com o primeiro aceso na cor forte.
///
/// Uma instância por música (o leitor passa a chave): trocar de música ou
/// sair do leitor para o click, e o andamento novo entra no próximo toque.
/// Onde não há motor (Web, Android 7) não ocupa lugar nenhum.
class ClickButton extends ConsumerStatefulWidget {
  const ClickButton({super.key, required this.bpm, this.timeSignature});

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

  Future<void> _toggle() async {
    if (_metronome.playing) return _metronome.stop();
    await _metronome.load(widget.bpm, widget.timeSignature);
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
    _metronome.stop();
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
          final playing = _metronome.playing;
          final first = beat == 0;
          return Tooltip(
            message: playing ? 'Parar o click' : 'Tocar o click',
            child: TextButton.icon(
              // Acende sem transição: a tela acompanha o som, não o atrasa.
              style: !playing
                  ? null
                  : TextButton.styleFrom(
                      animationDuration: Duration.zero,
                      backgroundColor:
                          first ? scheme.primary : scheme.primaryContainer,
                      foregroundColor:
                          first ? scheme.onPrimary : scheme.onPrimaryContainer,
                    ),
              onPressed: _toggle,
              icon: Icon(
                playing ? Icons.stop_rounded : Icons.music_note_rounded,
              ),
              // Largura fixa: trocar "72" por "3" não mexe no resto da faixa.
              label: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 28),
                child: Text(
                  playing ? (beat < 0 ? '·' : '${beat + 1}') : '${widget.bpm}',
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
