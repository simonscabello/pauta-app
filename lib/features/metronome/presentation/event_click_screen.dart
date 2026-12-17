import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/metronome/metronome.dart';
import '../../../core/responsive/app_breakpoints.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_bottom_action_bar.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_states.dart';
import '../../auth/application/auth_controller.dart';
import '../../events/domain/event_models.dart';
import '../../songs/data/song_repository.dart';
import '../../songs/presentation/lyrics_reader.dart';
import 'metronome_panel.dart';

/// O click do culto, para quem cuida dele: as músicas do culto em ordem, com
/// o metrônomo inteiro de cada uma, anterior e próxima em volta do Tocar e,
/// com espaço para dois painéis (tablet deitado, monitor), a letra ao lado. Veio do player do
/// pauta-metronomo. Trocar de música ou sair da tela para o click.
class EventClickScreen extends ConsumerStatefulWidget {
  const EventClickScreen({
    super.key,
    required this.teamId,
    required this.songs,
    required this.initialIndex,
  });

  /// A equipe **da escala**: o repertório e o papel vêm dela (armadilha 10).
  final String teamId;

  /// As músicas do culto, na ordem da escala.
  final List<EventSong> songs;
  final int initialIndex;

  @override
  ConsumerState<EventClickScreen> createState() => _EventClickScreenState();
}

class _EventClickScreenState extends ConsumerState<EventClickScreen> {
  late int _index = widget.initialIndex;

  // Lido aqui, e não no `dispose`: lá o `ref` já não vale.
  late final Metronome _metronome;

  @override
  void initState() {
    super.initState();
    _metronome = ref.read(metronomeProvider);
  }

  bool get _ours =>
      widget.songs.any((s) => _metronome.track == 'song:${s.songId}');

  void _move(int delta) {
    // A música sem BPM não tem painel para parar o click da anterior.
    if (_ours) _metronome.stop();
    setState(() => _index += delta);
  }

  @override
  void dispose() {
    if (_ours) _metronome.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      KeepScreenOn(child: ReaderThemed(child: Builder(builder: _buildScreen)));

  Widget _buildScreen(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final atual = widget.songs[_index];
    final full = ref.watch(
      songProvider((teamId: widget.teamId, songId: atual.songId)),
    );
    final song = full.valueOrNull?.data;
    // A música buscada agora vence a cópia da escala, como no leitor; sem o
    // BPM da equipe vale o da gravação, como em Andamento na música.
    final teamBpm = song != null ? song.tempoBpm : atual.tempoBpm;
    final bpm = teamBpm ?? (song != null ? song.bpm : atual.bpm);
    final meter = song != null ? song.timeSignature : atual.timeSignature;
    final leads = ref
        .watch(authControllerProvider)
        .teams
        .any((t) => t.teamId == widget.teamId && t.canManage);
    final supported = ref.watch(metronomeSupportedProvider).valueOrNull;
    final next =
        _index + 1 < widget.songs.length ? widget.songs[_index + 1] : null;
    final SongQueue queue = (
      previous: _index > 0 ? () => _move(-1) : null,
      next: next == null ? null : () => _move(1),
    );

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.lg,
        AppSpacing.screenPadding,
        0,
      ),
      child: AppContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              atual.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              [
                '${_index + 1} de ${widget.songs.length}',
                meter ?? '4/4',
                if (teamBpm == null && bpm != null) 'BPM da gravação',
                next == null ? 'Última música' : 'A seguir: ${next.title}',
              ].join(' · '),
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );

    final Widget click;
    if (supported == null) {
      click = const AppLoading();
    } else if (!supported || bpm == null) {
      click = Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              child: AppContentWidth(
                child: AppNotice(
                  message: !supported
                      ? 'Este aparelho não toca o metrônomo. No Android ele '
                          'precisa da versão 8 ou mais nova.'
                      : leads
                          ? 'Esta música ainda não tem BPM. Grave em Editar '
                              'música, na aba Tom.'
                          : 'Esta música ainda não tem BPM. Quem lidera a '
                              'equipe grava na música.',
                ),
              ),
            ),
          ),
          AppBottomActionBar(
            maxWidth: AppSpacing.contentMaxWidth,
            action: SongQueueRow(
              queue: queue,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
                ),
                onPressed: null,
                icon: const Icon(AppIcons.play),
                label: const Text('Sem click'),
              ),
            ),
          ),
        ],
      );
    } else {
      click = MetronomePanel(
        // A música chegando do servidor recria o painel uma vez (pode trazer
        // outro BPM, que ele carrega se estiver parado). Gravar o BPM aqui
        // recarrega a música mantendo a anterior, e não recria: o painel
        // continua com o "BPM … gravado na música." na tela.
        key: ValueKey('${atual.serviceId}:${atual.songId}:${song != null}'),
        songId: atual.songId,
        songBpm: bpm,
        timeSignature: meter,
        saveTeamId: leads ? widget.teamId : null,
        pinTransport: true,
        queue: queue,
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Click')),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final column = Column(
              children: [header, Expanded(child: click)],
            );
            if (box.maxWidth < AppBreakpoints.twoPanes) return column;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: column),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      0,
                      AppSpacing.lg,
                      AppSpacing.screenPadding,
                      AppSpacing.lg,
                    ),
                    child: AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              AppSpacing.sm,
                              AppSpacing.sm,
                              0,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Letra',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ),
                                const LyricsFontButtons(),
                              ],
                            ),
                          ),
                          Expanded(
                            // A rolagem do leitor: velocidade e "Rolar
                            // sozinho" embaixo; música nova começa do alto.
                            // Arrastar a letra para o lado troca de música,
                            // como no leitor da escala.
                            child: AutoScrollList(
                              restartKey: '$_index:${atual.songId}',
                              onSwipe: (delta) {
                                final to = _index + delta;
                                if (to >= 0 && to < widget.songs.length) {
                                  _move(delta);
                                }
                              },
                              children: [
                                full.when(
                                  loading: () => const AppLoading(),
                                  error: (_, __) => const Text(
                                    'Não foi possível carregar a letra.',
                                  ),
                                  data: (cached) => cached.data.hasLyrics
                                      ? LyricsText(lyrics: cached.data.lyrics!)
                                      : Text(
                                          'A letra desta música ainda não '
                                          'foi guardada no Pauta.',
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
