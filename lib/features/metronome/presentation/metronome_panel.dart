import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/metronome/metronome.dart';
import '../../../core/metronome/metronome_prefs.dart';
import '../../../core/metronome/tap_tempo.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/responsive/adaptive_dialog.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_bottom_action_bar.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_options_sheet.dart';
import '../../../shared/widgets/section_header.dart';
import '../../songs/data/song_repository.dart';
import 'rhythm_figure.dart';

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
    this.pinTransport = false,
    this.queue,
  });

  /// Anterior e próxima em volta do Tocar (o click do culto).
  final SongQueue? queue;

  /// Tocar preso ao rodapé, com o resto rolando por cima (a tela do
  /// metrônomo livre). Na folha do leitor ele vem logo abaixo dos tempos.
  final bool pinTransport;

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
    // Tocando esta mesma música (pelo click da barra do leitor), continua como está.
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

  Future<void> _pick<T>({
    required String title,
    required Map<T, String> options,
    required T selected,
    required ValueChanged<T> onSelected,
  }) async {
    final picked = await showAppOptionsSheet<T>(
      context: context,
      title: title,
      selected: selected,
      options: [
        for (final o in options.entries) AppOption(value: o.key, label: o.value),
      ],
    );
    if (picked != null) onSelected(picked.value);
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

        final transport = _Transport(
          free: widget.free,
          playing: playing,
          canStop: mine && (_metronome.playing || _metronome.paused),
          onToggle: _togglePlay,
          onStop: _metronome.stop,
          queue: widget.queue,
        );

        final outputs = <String?, String>{
          null: 'Automática',
          // A saída salva continua na lista mesmo desconectada.
          for (final o in {..._outputs, if (_prefs.output != null) _prefs.output!})
            o: o,
        };

        final content = Column(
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
            // O palco: o que se mexe tocando. O resto são ajustes.
            AppCard(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _BpmDial(
                    bpm: c.bpm,
                    count: _metronome.count,
                    onBpm: _setBpm,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Na música também (12/2026): como o − e o +, muda só ao
                  // vivo. O "Salvar" vem EMBAIXO: lado a lado, ele aparecia no
                  // segundo toque, empurrava o "Bater o tempo", e o toque
                  // seguinte gravava o BPM na música (visto no tablet).
                  Align(
                    child: _StageButton(
                      icon: AppIcons.handTap,
                      label: 'Bater o tempo',
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        final bpm = _tap.tap();
                        if (bpm != null) _setBpm(bpm);
                      },
                    ),
                  ),
                  if (canSave)
                    Align(
                      child: _StageButton(
                        icon: AppIcons.floppyDisk,
                        label: 'Salvar ${c.bpm} bpm na música',
                        onPressed: _savingBpm ? null : _saveBpm,
                      ),
                    ),
                  if (_saveMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        _saveMessage!,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.md),
                  ValueListenableBuilder<int>(
                    valueListenable: _metronome.beat,
                    builder: (context, beat, _) => _BeatBlocks(
                      states: c.accents,
                      current:
                          playing && _metronome.count.value == 0 ? beat : -1,
                      onTap: _cycleBeat,
                    ),
                  ),
                  _BeatLegend(
                    onClearAccents: c.accents.contains(1)
                        ? () => _change(
                              c.copyWith(
                                accents: [
                                  for (final s in c.accents) s == 1 ? 0 : s,
                                ],
                              ),
                            )
                        : null,
                  ),
                ],
              ),
            ),
            if (!widget.pinTransport) ...[
              const SizedBox(height: AppSpacing.md),
              transport,
            ],
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(title: 'Subdivisão'),
            _SubdivisionBar(
              meter: meter,
              selected: c.subdivision,
              onSelected: (n) => _change(c.copyWith(subdivision: n)),
            ),
            const SizedBox(height: AppSpacing.xl),
            AppGroup(
              title: 'Ritmo',
              children: [
                if (widget.free)
                  _ValueRow(
                    icon: AppIcons.musicNotes,
                    title: 'Compasso',
                    value: _signature,
                    onTap: () => _pick<String>(
                      title: 'Compasso',
                      options: {for (final t in timeSignatures) t: t},
                      selected: _signature,
                      onSelected: _setSignature,
                    ),
                  ),
                _ValueRow(
                  icon: AppIcons.timer,
                  title: 'Contagem',
                  value: countInOptions[c.countIn] ?? '',
                  onTap: () => _pick<int>(
                    title: 'Contagem de entrada',
                    options: countInOptions,
                    selected: c.countIn,
                    onSelected: (n) => _change(c.copyWith(countIn: n)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            AppGroup(
              title: 'Som',
              children: [
                _ValueRow(
                  icon: AppIcons.musicNote,
                  title: 'Timbre',
                  value: soundNames[c.sound],
                  onTap: () => _pick<int>(
                    title: 'Timbre',
                    options: {
                      for (final (i, name) in soundNames.indexed) i: name,
                    },
                    selected: c.sound,
                    onSelected: (i) => _setSound(c.copyWith(sound: i)),
                  ),
                ),
                _VolumeSlider(
                  icon: AppIcons.speakerHigh,
                  label: 'Volume principal',
                  value: c.mainVol,
                  onChanged: (v) =>
                      unawaited(_metronome.update(c.copyWith(mainVol: v))),
                  onChangeEnd: (v) => _setSound(c.copyWith(mainVol: v)),
                ),
                _VolumeSlider(
                  icon: AppIcons.triangle,
                  label: 'Volume do acento',
                  value: c.accentVol,
                  onChanged: (v) =>
                      unawaited(_metronome.update(c.copyWith(accentVol: v))),
                  onChangeEnd: (v) => _setSound(c.copyWith(accentVol: v)),
                ),
                // Só o Android deixa escolher; no navegador vale a do sistema.
                if (_outputs.isNotEmpty)
                  _ValueRow(
                    icon: AppIcons.headphones,
                    title: 'Saída de áudio',
                    value: _prefs.output ?? 'Automática',
                    onTap: () => _pick<String?>(
                      title: 'Saída de áudio',
                      options: outputs,
                      selected: _prefs.output,
                      onSelected: (o) async {
                        await _prefs.saveOutput(o);
                        await _metronome.setOutput(o);
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
              ],
            ),
          ],
        );

        if (!widget.pinTransport) return content;
        return Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.lg,
                  AppSpacing.screenPadding,
                  AppSpacing.xxl,
                ),
                child: AppContentWidth(child: content),
              ),
            ),
            AppBottomActionBar(
              maxWidth: AppSpacing.contentMaxWidth,
              action: transport,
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
          icon: AppIcons.minus,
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
          icon: AppIcons.plus,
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

/// O lima do tempo que soa, com a borda um tom abaixo: o cobalto é o que se
/// escolhe; o lima, o que está acontecendo agora.
const _limeEdge = Color(0xFFA9CF35);

/// Os tempos do compasso, tocáveis: normal → acento → mudo. O que soa agora
/// acende em lima, sem transição (a tela acompanha o som).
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
    final radius = BorderRadius.circular(AppSpacing.radiusMd);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: states.length * 84.0),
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
                          ? AppColors.brandLime
                          : state == 2
                              ? Colors.transparent
                              : state == 1
                                  ? scheme.primaryContainer
                                  : AppColors.disabledFill(scheme),
                      shape: RoundedRectangleBorder(
                        borderRadius: radius,
                        side: i == current
                            ? const BorderSide(color: _limeEdge, width: 2)
                            : BorderSide(
                                color: state == 1
                                    ? scheme.primary
                                    : state == 2
                                        ? scheme.outline
                                        : AppColors.raisedEdge(scheme),
                                width: state == 1 ? 2 : 1,
                              ),
                      ),
                      child: InkWell(
                        borderRadius: radius,
                        onTap: () => onTap(i),
                        child: SizedBox(
                          height: 68,
                          child: Center(
                            child: state == 2 && i != current
                                ? Icon(
                                    AppIcons.speakerSlash,
                                    color: scheme.onSurfaceVariant,
                                  )
                                : Text(
                                    '${i + 1}',
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: i == current
                                          ? AppColors.brandInk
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

/// O que cada cor dos tempos quer dizer, e "Sem acentos" quando há acento.
class _BeatLegend extends StatelessWidget {
  const _BeatLegend({required this.onClearAccents});

  final VoidCallback? onClearAccents;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style =
        theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);

    Widget item(Color fill, Color edge, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: edge, width: 1.5),
              ),
            ),
            const SizedBox(width: 5),
            Text(label, style: style),
          ],
        );

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: [
                item(scheme.primaryContainer, scheme.primary, 'Acento'),
                item(Colors.transparent, scheme.outline, 'Mudo'),
              ],
            ),
          ),
          if (onClearAccents != null)
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              onPressed: onClearAccents,
              child: const Text('Sem acentos'),
            ),
        ],
      ),
    );
  }
}

/// Botão dentro do palco ("Bater o tempo", "Salvar … na música"), com o canto
/// de controle do app.
class _StageButton extends StatelessWidget {
  const _StageButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}

/// Tocar e parar. No metrônomo livre, como no app nativo: Tocar/Pausar e
/// Parar (volta ao primeiro tempo), que só aparece quando há o que parar; na
/// música, Tocar/Parar.
class _Transport extends StatelessWidget {
  const _Transport({
    required this.free,
    required this.playing,
    required this.canStop,
    required this.onToggle,
    required this.onStop,
    this.queue,
  });

  final SongQueue? queue;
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
            ? (free ? AppIcons.pause : AppIcons.stop)
            : AppIcons.play,
      ),
      label: Text(playing ? (free ? 'Pausar' : 'Parar') : 'Tocar'),
    );
    if (queue case final queue?) {
      return SongQueueRow(queue: queue, child: main);
    }
    if (!free || !canStop) return main;
    return Row(
      children: [
        IconButton.filledTonal(
          tooltip: 'Parar',
          constraints: const BoxConstraints.tightFor(
            width: AppSpacing.buttonHeight,
            height: AppSpacing.buttonHeight,
          ),
          onPressed: onStop,
          icon: const Icon(AppIcons.stop),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: main),
      ],
    );
  }
}

/// Ir para a música anterior ou a próxima; nulo quando não há.
typedef SongQueue = ({VoidCallback? previous, VoidCallback? next});

/// O botão principal do click com anterior e próxima dos lados, como no
/// transporte do pauta-metronomo.
class SongQueueRow extends StatelessWidget {
  const SongQueueRow({super.key, required this.queue, required this.child});

  final SongQueue queue;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    Widget step(String tooltip, IconData icon, VoidCallback? onPressed) =>
        IconButton.filledTonal(
          tooltip: tooltip,
          constraints: const BoxConstraints.tightFor(
            width: AppSpacing.buttonHeight,
            height: AppSpacing.buttonHeight,
          ),
          onPressed: onPressed,
          icon: Icon(icon),
        );
    return Row(
      children: [
        step('Música anterior', AppIcons.caretLeft, queue.previous),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: child),
        const SizedBox(width: AppSpacing.md),
        step('Próxima música', AppIcons.caretRight, queue.next),
      ],
    );
  }
}

/// As subdivisões do compasso com a figura rítmica e o nome embaixo; a
/// escolhida em cobalto. Quando os rótulos não cabem numa linha sem encolher
/// abaixo de 13px, quebra em duas colunas para preservar a leitura.
class _SubdivisionBar extends StatelessWidget {
  const _SubdivisionBar({
    required this.meter,
    required this.selected,
    required this.onSelected,
  });

  final Meter meter;
  final int selected;
  final ValueChanged<int> onSelected;

  bool _fitsOneRow(
    BuildContext context,
    double maxWidth,
    TextStyle? style,
  ) {
    if (!maxWidth.isFinite || meter.subdivisions.isEmpty) return true;
    final cell = maxWidth / meter.subdivisions.length - AppSpacing.sm;
    final scaler = MediaQuery.textScalerOf(context);
    for (final label in meter.subdivisions.values) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      final fits = painter.width <= cell;
      painter.dispose();
      if (!fits) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(AppSpacing.radiusMd);
    final entries = meter.subdivisions.entries.toList();
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w600,
    );

    Widget tile(MapEntry<int, String> o) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Semantics(
            button: true,
            selected: o.key == selected,
            label: 'Subdivisão: ${o.value}',
            excludeSemantics: true,
            onTap: () => onSelected(o.key),
            child: Material(
              color: o.key == selected
                  ? AppColors.brandCobalt
                  : Colors.transparent,
              borderRadius: radius,
              child: InkWell(
                borderRadius: radius,
                onTap: () => onSelected(o.key),
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    color: o.key == selected
                        ? Colors.white
                        : scheme.onSurface,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.sm,
                    ),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 36,
                          child: Center(
                            child: RhythmFigureView(
                              rhythmFigureFor(meter, o.key),
                              height: 34,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        // Só encolhe com a fonte do celular bem aumentada:
                        // "Semicolcheias" partida no meio não se lê.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            o.value,
                            style: labelStyle?.copyWith(
                              color: o.key == selected
                                  ? Colors.white
                                  : scheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xs + 2),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (entries.length <= 2 ||
              _fitsOneRow(context, constraints.maxWidth, labelStyle)) {
            return Row(
              children: [for (final o in entries) Expanded(child: tile(o))],
            );
          }
          return Column(
            children: [
              for (var i = 0; i < entries.length; i += 2) ...[
                if (i > 0) const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(child: tile(entries[i])),
                    Expanded(
                      child: i + 1 < entries.length
                          ? tile(entries[i + 1])
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Linha de ajuste com o valor atual e a seta; abre a lista para escolher.
class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Com a fonte grande, o valor desce para baixo do nome: lado a lado, o
    // título quebrava letra por letra.
    if (MediaQuery.textScalerOf(context).scale(10) > 13) {
      return AppGroupRow(
        icon: icon,
        title: title,
        subtitle: value,
        onTap: onTap,
      );
    }
    return AppGroupRow(
      icon: icon,
      title: title,
      onTap: onTap,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Icon(
            AppIcons.caretRight,
            size: 20,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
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
    // O mesmo recuo e o mesmo ícone de [AppGroupRow]: o volume é uma linha
    // do grupo Som, com a régua embaixo do nome.
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(label, style: theme.textTheme.titleSmall),
                    ),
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
                  inactiveColor: scheme.primaryContainer,
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  semanticFormatterCallback: (v) =>
                      '$label ${(v * 100).round()} por cento',
                  onChanged: onChanged,
                  onChangeEnd: onChangeEnd,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
