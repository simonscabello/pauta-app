import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/metronome/metronome.dart';
import '../../../core/metronome/metronome_prefs.dart';
import '../../../core/metronome/tap_tempo.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/responsive/adaptive_dialog.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../songs/data/song_repository.dart';

/// Os ajustes do click da música, numa folha sobre o leitor. BPM e compasso
/// são da música; o BPM mexe ao vivo, e quem lidera a equipe ([saveTeamId])
/// pode gravá-lo na música ([onBpmSaved] avisa o leitor). Subdivisão,
/// contagem, acentos e o som ficam no aparelho.
Future<void> showMetronomeSheet(
  BuildContext context, {
  required String songId,
  required String title,
  required int bpm,
  required String? timeSignature,
  String? saveTeamId,
  ValueChanged<int>? onBpmSaved,
}) =>
    showAdaptiveSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            0,
            AppSpacing.xl,
            AppSpacing.xl,
          ),
          child: MetronomePanel(
            songId: songId,
            title: title,
            songBpm: bpm,
            timeSignature: timeSignature,
            saveTeamId: saveTeamId,
            onBpmSaved: onBpmSaved,
          ),
        ),
      ),
    );

/// O metrônomo inteiro: BPM, tempos (acento, normal, mudo), tocar, ritmo e
/// som. Com [songId] é o click daquela música; sem, é o metrônomo livre, com
/// o compasso e o BPM escolhidos aqui e guardados no aparelho.
class MetronomePanel extends ConsumerStatefulWidget {
  const MetronomePanel({
    super.key,
    this.songId,
    this.title,
    this.songBpm,
    this.timeSignature,
    this.saveTeamId,
    this.onBpmSaved,
  });

  final String? songId;
  final String? title;
  final int? songBpm;
  final String? timeSignature;

  /// A equipe da música, só para quem a lidera: libera gravar o BPM.
  final String? saveTeamId;
  final ValueChanged<int>? onBpmSaved;

  bool get free => songId == null;

  @override
  ConsumerState<MetronomePanel> createState() => _MetronomePanelState();
}

class _MetronomePanelState extends ConsumerState<MetronomePanel> {
  late final Metronome _metronome = ref.read(metronomeProvider);
  late final MetronomePrefs _prefs = ref.read(metronomePrefsProvider);
  final _tap = TapTempo();
  late String _signature;
  int? _savedBpm;
  bool _savingBpm = false;
  String? _saveMessage;
  List<String> _outputs = const [];

  String get _track => widget.free ? 'free' : 'song:${widget.songId}';

  @override
  void initState() {
    super.initState();
    final MetronomeConfig initial;
    if (widget.free) {
      final (config, signature) = _prefs.free;
      initial = config;
      _signature = signature;
    } else {
      _signature = widget.timeSignature ?? '4/4';
      initial =
          _prefs.forSong(widget.songId!, widget.songBpm!, widget.timeSignature);
    }
    // Tocando esta mesma música (pela faixa do leitor), continua como está.
    // Parado, carrega de novo: a liderança pode ter mudado BPM ou compasso.
    final live = _metronome.track == _track &&
        (_metronome.playing || _metronome.paused);
    if (!live) unawaited(_metronome.load(_track, initial));
    _metronome.outputs().then((list) {
      if (mounted) setState(() => _outputs = list);
    });
  }

  /// Muda o click na hora e guarda no aparelho o que é da pessoa.
  void _change(MetronomeConfig config) {
    unawaited(_metronome.update(config));
    if (widget.free) {
      unawaited(_prefs.saveFree(config, _signature));
    } else {
      unawaited(_prefs.saveSongRhythm(widget.songId!, config));
    }
  }

  void _setBpm(int bpm) {
    final config = _metronome.config.copyWith(bpm: bpm);
    // O BPM da música é da equipe: aqui ele só muda ao vivo.
    widget.free ? _change(config) : unawaited(_metronome.update(config));
  }

  void _setSignature(String signature) {
    final meter = meterOf(signature);
    final c = _metronome.config;
    setState(() => _signature = signature);
    _change(
      c.copyWith(
        beats: meter.beats,
        accents: meter.defaultAccents,
        subdivision: meter.subdivisions.containsKey(c.subdivision)
            ? c.subdivision
            : meter.defaultSubdivision,
      ),
    );
  }

  void _cycleBeat(int index) {
    final accents = [..._metronome.config.accents];
    accents[index] = (accents[index] + 1) % 3;
    HapticFeedback.selectionClick();
    _change(_metronome.config.copyWith(accents: accents));
  }

  void _setSound(MetronomeConfig config) {
    unawaited(_metronome.update(config));
    unawaited(_prefs.saveSound(config));
  }

  Future<void> _togglePlay() async {
    if (_metronome.playing) {
      return widget.free ? _metronome.pause() : _metronome.stop();
    }
    // Dentro do toque, antes de qualquer `await` (Safari).
    _metronome.prime();
    if (_metronome.track != _track) {
      await _metronome.load(_track, _metronome.config);
    }
    if (await _metronome.play() || !mounted) return;
    showAppSnackBar(
      context,
      'O aparelho não liberou o som agora. Há uma ligação em andamento?',
    );
  }

  Future<void> _saveBpm() async {
    final bpm = _metronome.config.bpm;
    final teamId = widget.saveTeamId!;
    final songId = widget.songId!;
    // O container vive mais que a folha: fechá-la no meio da gravação não
    // pode deixar o leitor e o repertório com o BPM antigo.
    final container = ProviderScope.containerOf(context, listen: false);
    final onSaved = widget.onBpmSaved;
    setState(() {
      _savingBpm = true;
      _saveMessage = null;
    });
    try {
      await container
          .read(songRepositoryProvider)
          .update(teamId, songId, {'tempoBpm': bpm});
      container.invalidate(songProvider((teamId: teamId, songId: songId)));
      container.invalidate(songCatalogProvider);
      onSaved?.call(bpm);
      if (mounted) {
        setState(() {
          _savedBpm = bpm;
          _saveMessage = 'BPM $bpm gravado na música.';
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _saveMessage = error.message);
    } finally {
      if (mounted) setState(() => _savingBpm = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: _metronome,
      builder: (context, _) {
        final c = _metronome.config;
        final mine = _metronome.track == _track;
        final playing = mine && _metronome.playing;
        final meter = meterOf(_signature);
        final songBpm = _savedBpm ?? widget.songBpm;
        final canSave = widget.saveTeamId != null && songBpm != c.bpm;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.title != null) ...[
              Text(
                widget.title!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                'Compasso $_signature, da música',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            _BpmDial(
              bpm: c.bpm,
              count: _metronome.count,
              onBpm: _setBpm,
            ),
            if (canSave)
              Align(
                child: TextButton.icon(
                  onPressed: _savingBpm ? null : _saveBpm,
                  icon: const Icon(Icons.save_outlined),
                  label: Text('Salvar ${c.bpm} bpm na música'),
                ),
              ),
            if (_saveMessage != null)
              Text(
                _saveMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            if (widget.free)
              Align(
                child: TextButton.icon(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    final bpm = _tap.tap();
                    if (bpm != null) _setBpm(bpm);
                  },
                  icon: const Icon(Icons.touch_app_outlined),
                  label: const Text('Bater o tempo'),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            ValueListenableBuilder<int>(
              valueListenable: _metronome.beat,
              builder: (context, beat, _) => _BeatBlocks(
                states: c.accents,
                current: playing && _metronome.count.value == 0 ? beat : -1,
                onTap: _cycleBeat,
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Toque num tempo: normal, acento ou mudo',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                TextButton(
                  onPressed: c.accents.contains(1)
                      ? () => _change(
                            c.copyWith(
                              accents: [
                                for (final s in c.accents) s == 1 ? 0 : s,
                              ],
                            ),
                          )
                      : null,
                  child: const Text('Sem acentos'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _Transport(
              free: widget.free,
              playing: playing,
              canStop: mine && (_metronome.playing || _metronome.paused),
              onToggle: _togglePlay,
              onStop: _metronome.stop,
            ),
            const SizedBox(height: AppSpacing.xl),
            const _SectionTitle('Ritmo'),
            if (widget.free)
              _Choices<String>(
                label: 'Compasso',
                options: {for (final t in timeSignatures) t: t},
                selected: _signature,
                onSelected: _setSignature,
              ),
            _Choices<int>(
              label: 'Subdivisão',
              options: meter.subdivisions,
              selected: c.subdivision,
              onSelected: (n) => _change(c.copyWith(subdivision: n)),
            ),
            _Choices<int>(
              label: 'Contagem de entrada',
              options: countInOptions,
              selected: c.countIn,
              onSelected: (n) => _change(c.copyWith(countIn: n)),
            ),
            const SizedBox(height: AppSpacing.lg),
            const _SectionTitle('Som'),
            _Choices<int>(
              label: 'Timbre',
              options: {
                for (final (i, name) in soundNames.indexed) i: name,
              },
              selected: c.sound,
              onSelected: (i) => _setSound(c.copyWith(sound: i)),
            ),
            _VolumeSlider(
              icon: Icons.volume_up_outlined,
              label: 'Volume principal',
              value: c.mainVol,
              onChanged: (v) =>
                  unawaited(_metronome.update(c.copyWith(mainVol: v))),
              onChangeEnd: (v) => _setSound(c.copyWith(mainVol: v)),
            ),
            _VolumeSlider(
              icon: Icons.change_history_rounded,
              label: 'Volume do acento',
              value: c.accentVol,
              onChanged: (v) =>
                  unawaited(_metronome.update(c.copyWith(accentVol: v))),
              onChangeEnd: (v) => _setSound(c.copyWith(accentVol: v)),
            ),
            // Só o Android deixa escolher; no navegador vale a do sistema.
            if (_outputs.isNotEmpty)
              _Choices<String?>(
                label: 'Saída de áudio',
                options: {
                  null: 'Automática',
                  // A saída salva continua na lista mesmo desconectada.
                  for (final o in {..._outputs, if (_prefs.output != null) _prefs.output!})
                    o: o,
                },
                selected: _prefs.output,
                onSelected: (o) async {
                  await _prefs.saveOutput(o);
                  await _metronome.setOutput(o);
                  if (mounted) setState(() {});
                },
              ),
          ],
        );
      },
    );
  }
}

/// O BPM grande com − e +: toque muda 1, segurar muda 5. Na contagem de
/// entrada mostra quantos tempos faltam.
class _BpmDial extends StatelessWidget {
  const _BpmDial({required this.bpm, required this.count, required this.onBpm});

  final int bpm;
  final ValueNotifier<int> count;
  final ValueChanged<int> onBpm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _StepButton(
          icon: Icons.remove_rounded,
          label: 'Diminuir o BPM (segure para 5)',
          onStep: (n) => onBpm(bpm - n),
        ),
        Expanded(
          child: ValueListenableBuilder<int>(
            valueListenable: count,
            builder: (context, left, _) => Semantics(
              label: left > 0 ? 'Contagem: faltam $left' : '$bpm bpm',
              excludeSemantics: true,
              child: Column(
                children: [
                  Text(
                    '${left > 0 ? left : bpm}',
                    style: theme.textTheme.displayLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: left > 0 ? scheme.primary : scheme.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    left > 0 ? 'Contagem' : 'BPM',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        ),
        _StepButton(
          icon: Icons.add_rounded,
          label: 'Aumentar o BPM (segure para 5)',
          onStep: (n) => onBpm(bpm + n),
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.label,
    required this.onStep,
  });

  final IconData icon;
  final String label;
  final ValueChanged<int> onStep;

  // Sem tooltip: no celular ele também é de toque longo e engoliria o "segurar
  // para 5". O rótulo vai para o leitor de tela pela semântica.
  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          label: label,
          child: GestureDetector(
            onLongPress: () {
              HapticFeedback.mediumImpact();
              onStep(5);
            },
            child: IconButton.filledTonal(
              iconSize: 28,
          constraints: const BoxConstraints.tightFor(width: 56, height: 56),
              onPressed: () {
                HapticFeedback.selectionClick();
                onStep(1);
              },
              icon: Icon(icon),
            ),
          ),
        ),
      );
}

/// Os tempos do compasso, tocáveis: normal → acento → mudo. O que soa agora
/// acende sem transição (a tela acompanha o som).
class _BeatBlocks extends StatelessWidget {
  const _BeatBlocks({
    required this.states,
    required this.current,
    required this.onTap,
  });

  final List<int> states;
  final int current;
  final ValueChanged<int> onTap;

  static const _names = ['normal', 'acento', 'mudo'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: states.length * 64.0),
        child: Row(
          children: [
            for (final (i, state) in states.indexed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Semantics(
                    button: true,
                    label: 'Tempo ${i + 1}: ${_names[state]}. Toque para mudar',
                    onTap: () => onTap(i),
                    excludeSemantics: true,
                    child: Material(
                      color: i == current
                          ? scheme.primary
                          : state == 2
                              ? Colors.transparent
                              : state == 1
                                  ? scheme.primaryContainer
                                  : scheme.surfaceContainerHighest,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        side: BorderSide(
                          color: state == 1 ? scheme.primary : scheme.outlineVariant,
                          width: state == 1 ? 2 : 1,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        onTap: () => onTap(i),
                        child: SizedBox(
                          height: 56,
                          child: Center(
                            child: state == 2 && i != current
                                ? Icon(
                                    Icons.volume_off_outlined,
                                    color: scheme.onSurfaceVariant,
                                  )
                                : Text(
                                    '${i + 1}',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: i == current
                                          ? scheme.onPrimary
                                          : state == 1
                                              ? scheme.onPrimaryContainer
                                              : scheme.onSurface,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Tocar e parar. No metrônomo livre, como no app nativo: Tocar/Pausar e
/// Parar (volta ao primeiro tempo); na música, Tocar/Parar.
class _Transport extends StatelessWidget {
  const _Transport({
    required this.free,
    required this.playing,
    required this.canStop,
    required this.onToggle,
    required this.onStop,
  });

  final bool free;
  final bool playing;
  final bool canStop;
  final VoidCallback onToggle;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final main = FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
      ),
      onPressed: onToggle,
      icon: Icon(
        playing
            ? (free ? Icons.pause_rounded : Icons.stop_rounded)
            : Icons.play_arrow_rounded,
      ),
      label: Text(playing ? (free ? 'Pausar' : 'Parar') : 'Tocar'),
    );
    if (!free) return main;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
            ),
            onPressed: canStop ? onStop : null,
            icon: const Icon(Icons.stop_rounded),
            label: const Text('Parar'),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(flex: 2, child: main),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(
        text,
        style: theme.textTheme.titleSmall
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// Escolha única em chips, como no formulário da música.
class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final o in options.entries)
                ChoiceChip(
                  label: Text(o.value),
                  selected: o.key == selected,
                  onSelected: (_) => onSelected(o.key),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VolumeSlider extends StatelessWidget {
  const _VolumeSlider({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final IconData icon;
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        Icon(icon, color: scheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
                  Text(
                    '${(value * 100).round()}%',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Slider(
                value: value,
                semanticFormatterCallback: (v) =>
                    '$label ${(v * 100).round()} por cento',
                onChanged: onChanged,
                onChangeEnd: onChangeEnd,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
