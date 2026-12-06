import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/metronome/metronome.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../songs/presentation/lyrics_reader.dart' show KeepScreenOn;
import 'metronome_panel.dart';

/// Perfil › Metrônomo: o metrônomo livre, para estudar sem música da escala.
/// Compasso, BPM e o resto ficam guardados no aparelho; sair da tela para.
class FreeMetronomeScreen extends ConsumerStatefulWidget {
  const FreeMetronomeScreen({super.key});

  @override
  ConsumerState<FreeMetronomeScreen> createState() =>
      _FreeMetronomeScreenState();
}

class _FreeMetronomeScreenState extends ConsumerState<FreeMetronomeScreen> {
  // Lido aqui, e não no `dispose`: lá o `ref` já não vale.
  late final Metronome _metronome;

  @override
  void initState() {
    super.initState();
    _metronome = ref.read(metronomeProvider);
  }

  @override
  void dispose() {
    if (_metronome.track == 'free') _metronome.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final supported = ref.watch(metronomeSupportedProvider).valueOrNull;
    return KeepScreenOn(
      child: Scaffold(
        appBar: AppBar(title: const Text('Metrônomo')),
        // Só monta os controles depois de saber que há motor: no Android 7 o
        // primeiro comando já daria erro.
        body: supported == null
            ? const Center(child: CircularProgressIndicator())
            : !supported
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.screenPadding),
                  child: Text(
                    'Este aparelho não toca o metrônomo. No Android ele '
                    'precisa da versão 8 ou mais nova.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : const SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.lg,
                  AppSpacing.screenPadding,
                  AppSpacing.xxl,
                ),
                child: AppContentWidth(child: MetronomePanel()),
              ),
      ),
    );
  }
}
