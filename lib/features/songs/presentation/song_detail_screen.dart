import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/responsive/adaptive_dialog.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_badge.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_detail_header.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_states.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/app_menu_item.dart';
import '../../../shared/widgets/song_cover.dart';
import '../../auth/application/auth_controller.dart';
import '../../events/domain/setlist_duration.dart';
import '../../suggestions/data/suggestion_repository.dart';
import '../data/song_repository.dart';
import '../domain/song_history.dart';
import '../domain/song_models.dart';
import '../../metronome/presentation/metronome_panel.dart';
import 'song_resources.dart';
import 'song_theme_picker.dart';
import 'lyrics_reader.dart';

export 'lyrics_reader.dart' show SongLyricsScreen;

class SongDetailScreen extends ConsumerWidget {
  const SongDetailScreen({
    super.key,
    required this.teamId,
    required this.songId,
  });

  final String teamId;
  final String songId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final args = (teamId: teamId, songId: songId);
    final cached = ref.watch(songProvider(args));
    final song = cached.whenData((value) => value.data);
    // A equipe DESTA música, e não a primeira da lista: quem participa de duas
    // veria o lápis de editar num repertório onde é apenas membro.
    final canManage = ref
            .watch(authControllerProvider)
            .teams
            .where((t) => t.teamId == teamId)
            .firstOrNull
            ?.canManage ??
        false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Música'),
        actions: [
          if (canManage)
            IconButton(
              tooltip: 'Editar',
              icon: const Icon(AppIcons.pencilSimple),
              onPressed: () => context.push(
                '/equipe/musicas/$songId/editar',
                extra: song.valueOrNull,
              ),
            ),
          // Só depois que a música carregou: o rótulo do menu depende de ela
          // estar arquivada ou não, e um menu que muda de texto sozinho depois
          // de aberto seria pior que menu nenhum.
          if (canManage && song.valueOrNull != null)
            PopupMenuButton<String>(
              tooltip: 'Mais opções',
              onSelected: (value) => switch (value) {
                'delete' => _delete(context, ref, song.value!),
                _ => _toggleArchived(context, ref, song.value!),
              },
              itemBuilder: (menuContext) => [
                appMenuItem(
                  value: 'archive',
                  icon: song.value!.isArchived
                      ? AppIcons.arrowCounterClockwise
                      : AppIcons.tray,
                  label: song.value!.isArchived ? 'Restaurar' : 'Arquivar',
                ),
                appMenuItem(
                  value: 'delete',
                  icon: AppIcons.trash,
                  label: 'Excluir música',
                  destructive: true,
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: AppContentWidth.reading(
          child: song.when(
            loading: () => const AppLoading(),
            error: (error, _) => AppErrorState(
              message: error is ApiException
                  ? error.message
                  : 'Não foi possível carregar a música.',
              onRetry: () => ref.invalidate(songProvider(args)),
            ),
            data: (value) => _Body(
              song: value,
              teamId: teamId,
              showHistory: canManage,
              cachedAt: cached.valueOrNull?.cachedAt,
            ),
          ),
        ),
      ),
    );
  }

  /// Arquivar tira a música do repertório do dia a dia sem apagá-la: é o que
  /// sobra quando excluir não é possível (a música já entrou em escala) e o
  /// que se quer quando ela só saiu de uso. O caminho de volta fica em
  /// Repertório → arquivadas.
  ///
  /// [confirm] falso quando a pergunta já foi feita — pelo diálogo que oferece
  /// arquivar no lugar da exclusão recusada.
  Future<void> _toggleArchived(
    BuildContext context,
    WidgetRef ref,
    Song song, {
    bool confirm = true,
  }) async {
    final restoring = song.isArchived;

    if (!restoring && confirm) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Arquivar ${song.title}?',
        message: 'Ela sai do repertório, mas continua nas escalas em que já '
            'foi tocada. Dá para restaurar depois.',
        confirmLabel: 'Arquivar',
      );
      if (!confirmed || !context.mounted) return;
    }

    try {
      await ref.read(songRepositoryProvider).setArchived(
            teamId,
            songId,
            isArchived: !restoring,
          );
      ref.invalidate(songProvider((teamId: teamId, songId: songId)));
      ref.invalidate(songCatalogProvider);
      ref.invalidate(myLearningSongsProvider);
      if (context.mounted) {
        showAppSnackBar(
          context,
          restoring
              ? '${song.title} voltou para o repertório.'
              : '${song.title} foi arquivada.',
          tone: AppTone.success,
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        showAppSnackBar(context, e.message, tone: AppTone.danger);
      }
    }
  }

  /// Excluir de vez: a música cadastrada por engano, repetida, ou que nunca
  /// chegou a ser cantada.
  ///
  /// A regra 21 continua no servidor: música que já entrou em escala não se
  /// exclui, para as escalas passadas não ficarem com buraco. A tela não tenta
  /// adivinhar isso antes — o histórico que ela tem só conta escala publicada
  /// e passada, e um rascunho também segura a música. Quando o servidor recusa
  /// (`SONG_IN_USE`), a resposta vira a oferta de arquivar, que é o que a
  /// pessoa provavelmente queria: tirar a música da frente.
  Future<void> _delete(BuildContext context, WidgetRef ref, Song song) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Excluir "${song.title}"?',
      message: 'Ela sai do repertório de vez, com letra, links e hinários, e '
          'não dá para desfazer. Para só tirar do dia a dia, arquive.',
      confirmLabel: 'Excluir música',
      cancelLabel: 'Manter',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(songRepositoryProvider).remove(teamId, songId);
    } on ApiException catch (e) {
      if (!context.mounted) return;
      if (e.code == 'SONG_IN_USE') {
        await _offerArchive(context, ref, song);
      } else {
        showAppSnackBar(context, e.message, tone: AppTone.danger);
      }
      return;
    }

    ref.invalidate(songCatalogProvider);
    ref.invalidate(myLearningSongsProvider);
    // A análise conta as ativas e as que nunca entraram em escala — esta era
    // uma delas.
    ref.invalidate(repertoireHealthProvider(teamId));
    // Uma sugestão que apontava para esta música perdeu o vínculo (o servidor
    // anula o `songId` e guarda o título): quem voltar para ela precisa ver
    // isso, e não um atalho para uma música que não existe mais.
    ref.invalidate(suggestionsProvider);
    ref.invalidate(suggestionProvider);
    ref.invalidate(openSuggestionCountProvider);
    ref.invalidate(eventSuggestionsProvider);
    if (!context.mounted) return;

    // O `Navigator` desta tela, e não o do go_router: ela também é aberta por
    // cima de telas empilhadas à mão (o detalhe de uma sugestão). Aberta por
    // link direto, sem tela embaixo, volta ao repertório.
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go('/equipe/musicas');
    }
    showAppSnackBar(
      context,
      '${song.title} foi excluída.',
      tone: AppTone.success,
    );
  }

  /// A exclusão recusada porque a música já está em escala.
  Future<void> _offerArchive(
    BuildContext context,
    WidgetRef ref,
    Song song,
  ) async {
    // Já arquivada, não há o que oferecer: só dizer por que ela fica.
    if (song.isArchived) {
      showAppSnackBar(
        context,
        '${song.title} já entrou em escala e não pode ser excluída. '
        'Ela continua arquivada.',
        tone: AppTone.warning,
      );
      return;
    }

    final archive = await showConfirmDialog(
      context,
      title: 'Esta música já entrou em escala',
      message: 'Excluir "${song.title}" abriria um buraco nas escalas em que '
          'ela aparece. Arquivar tira a música do repertório e mantém essas '
          'escalas como estão.',
      confirmLabel: 'Arquivar',
      cancelLabel: 'Manter como está',
    );
    if (!archive || !context.mounted) return;

    await _toggleArchived(context, ref, song, confirm: false);
  }
}

/// A tela da música, na ordem em que o músico a usa: **o que é** (nome,
/// artista, temas), **como ensaiar** (cifra, letra, YouTube, Spotify), os
/// detalhes (tom, andamento, duração) e por último **quando foi cantada** —
/// consulta de quem monta o culto.
///
/// Desde 12/2026 os detalhes saíram do topo, onde ocupavam o lugar mais
/// nobre da tela com o que menos se procura aqui (o tom que vale é o da
/// escala), e a prévia da letra saiu: a porta **Letra** já abre a letra.
class _Body extends StatelessWidget {
  const _Body({
    required this.song,
    required this.teamId,
    required this.showHistory,
    this.cachedAt,
  });

  final Song song;
  final String teamId;

  /// Quando a música veio do aparelho, sem rede: o leitor avisa.
  final DateTime? cachedAt;

  /// Só para quem lidera: o histórico é relatório, e o servidor o recusa ao
  /// integrante. Pedir e esconder o erro seria uma requisição à toa.
  final bool showHistory;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.lg,
        AppSpacing.screenPadding,
        AppSpacing.xxl,
      ),
      children: [
        // O nome num cartão, como os blocos de baixo (12/2026): solto no
        // papel, parecia largado na tela.
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(song: song),
              // Logo abaixo do nome: é a resposta de "esta música serve para
              // o culto que estou montando?". Sem tema nenhum, some calada —
              // cobrar classificação de 1.210 músicas numa tela de leitura
              // seria alarme.
              if (song.themes.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                SongThemeChips(themes: song.themes),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _Preparation(
          song: song,
          cachedAt: cachedAt,
          manageTeamId: showHistory ? teamId : null,
        ),
        _MyNote(song: song, teamId: teamId),
        _Details(song: song, teamId: teamId, canManage: showHistory),
        if (showHistory) _SongHistorySection(teamId: teamId, songId: song.id),
      ],
    );
  }
}

void _openLyrics(
  BuildContext context,
  Song song, {
  bool chordMode = false,
  DateTime? cachedAt,
  String? manageTeamId,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SongLyricsScreen(
        song: song,
        chordMode: chordMode,
        cachedAt: cachedAt,
        manageTeamId: manageTeamId,
      ),
    ),
  );
}

bool _filled(String? value) => value != null && value.trim().isNotEmpty;

/// A anotação de quem lê, que só ela vê: "capo 2", "entro no segundo
/// refrão". A cifra e o recado da escala são da equipe; isto é de cada um, e
/// vale em toda escala com a música.
class _MyNote extends ConsumerWidget {
  const _MyNote({required this.song, required this.teamId});

  final Song song;
  final String teamId;

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final text = await showAdaptiveSheet<String>(
      context: context,
      maxWidth: AppSpacing.formMaxWidth,
      builder: (_) => MyNoteSheet(initial: song.myNote ?? ''),
    );
    if (text == null || !context.mounted) return;
    try {
      await ref
          .read(songRepositoryProvider)
          .setMyNote(teamId, song.id, text.trim());
      ref.invalidate(songProvider((teamId: teamId, songId: song.id)));
    } on ApiException catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, error.message, tone: AppTone.danger);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = song.myNote?.trim() ?? '';
    // A folga vem antes, como nos grupos de baixo: com ela depois, o grupo
    // ficava colado na grade de recursos e somava duas folgas antes de
    // "Detalhes".
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: AppGroup(
        title: 'Minha anotação',
        children: [
          AppGroupRow(
            icon: AppIcons.notePencil,
            title: note.isEmpty ? 'Anotar algo para você' : note,
            subtitle: note.isEmpty ? null : 'Só você vê.',
            onTap: () => _edit(context, ref),
          ),
        ],
      ),
    );
  }
}

/// A folha de escrever uma anotação que só a pessoa vê. Devolve o texto
/// (vazio apaga) ou nulo quando fecha sem salvar. A da música vale em toda
/// escala; a da escala (`event_song_sheet.dart`) só naquele culto.
class MyNoteSheet extends StatefulWidget {
  const MyNoteSheet({
    super.key,
    required this.initial,
    this.subtitle = 'Só você vê, em qualquer escala com esta música.',
    this.hint = 'Ex.: capo 2, entro no segundo refrão',
    this.maxLength = 2000,
  });

  final String initial;
  final String subtitle;
  final String hint;
  final int maxLength;

  @override
  State<MyNoteSheet> createState() => _MyNoteSheetState();
}

class _MyNoteSheetState extends State<MyNoteSheet> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      // A folha não sobe sozinha com o teclado.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            0,
            AppSpacing.xl,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Minha anotação', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                widget.subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _controller,
                autofocus: true,
                minLines: 3,
                maxLines: 8,
                maxLength: widget.maxLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(hintText: widget.hint),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(_controller.text),
                child: const Text('Salvar anotação'),
              ),
              if (widget.initial.isNotEmpty)
                TextButton(
                  onPressed: () => Navigator.of(context).pop(''),
                  child: const Text('Apagar anotação'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.song});

  final Song song;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sem vídeo não há capa, e a nota vazia só tiraria espaço do título.
        if (SongCover.thumbnailUrl(song.youtubeUrl) != null) ...[
          SongCover(youtubeUrl: song.youtubeUrl, size: 64),
          const SizedBox(width: AppSpacing.lg),
        ],
        Expanded(
          child: AppDetailHeader(
            // O número já vai na linha dos hinários abaixo; repeti-lo no título
            // mostrava o mesmo número duas vezes.
            title: song.title,
            badges: [
              if (song.isNew)
                const AppBadge(
                  label: 'Nova',
                  tone: AppTone.info,
                  semanticsLabel: 'A equipe está aprendendo esta música',
                ),
              // Aberta a partir de uma escala antiga, a música arquivada não
              // teria como se explicar: some do repertório e continua ali.
              if (song.isArchived)
                const AppBadge(
                  label: 'Arquivada',
                  tone: AppTone.warning,
                  semanticsLabel: 'Esta música está fora do repertório',
                ),
            ],
            // Sem artista nem compositor (quase todo hino), nada: "Sem artista"
            // em caixa alta no topo da tela não dizia nada a ninguém.
            overline: [song.artist, song.composer]
                    .any((part) => part != null && part.trim().isNotEmpty)
                ? song.subtitle
                : null,
            lines: [
              // Os hinários, todos: aqui é a tela da música, e a que está no
              // Cantor Cristão e no HCC precisa mostrar os dois números -- é
              // justamente o que a estrutura anterior não sabia dizer. A escala
              // mostra só a principal, porque lá cabe uma.
              if (song.hymnals.isNotEmpty)
                Text(
                  song.hymnals
                      .map((ref) => '${ref.number} ${ref.name}')
                      .join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tom, andamento e duração — **só os que existem**, num grupo discreto
/// depois da preparação. O tipo saiu em 12/2026: o hinário no cabeçalho já
/// diz que é hino, e a aba do repertório já separou.
///
/// **O andamento abre o metrônomo** com o BPM da música (o da equipe, senão o
/// da gravação): antes o click só se achava dentro do leitor, e música sem
/// letra nem cifra não chegava a ele. Quem lidera salva o BPM ali mesmo.
///
/// Sem o tom da equipe, o da gravação entra com o próprio nome ("Tom da
/// gravação"): são coisas diferentes. O que falta preencher é cobrado na
/// Análise do repertório, e não aqui.
class _Details extends ConsumerWidget {
  const _Details({
    required this.song,
    required this.teamId,
    required this.canManage,
  });

  final Song song;
  final String teamId;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasKey = _filled(song.defaultKey);
    final hasRecording = _filled(song.originalKey);
    final clickBpm = song.tempoBpm ?? song.bpm;
    final hasPace = paceLabel(song.pace) != '—';
    // Calma · 72 bpm · 6/8. Sem nada da equipe, o BPM da gravação.
    final pace = [
      if (hasPace) paceLabel(song.pace),
      if (song.tempoBpm case final bpm?) ...[
        '$bpm bpm',
        if (song.timeSignature case final meter?) meter,
      ],
    ];
    if (pace.isEmpty && song.bpm != null) pace.add('${song.bpm} bpm');

    // Metade da linha para o valor, que quebra dentro dela: solto, com a
    // fonte maior (12/2026), "G (capo 2)" num celular estreito empurrava o
    // rótulo para fora da linha.
    Widget value(String text) => Expanded(
          child: Text(
            text,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        );

    final rows = [
      if (hasKey || hasRecording)
        AppGroupRow(
          title: hasKey ? 'Tom' : 'Tom da gravação',
          // Anotação antiga ("G (capo 2)") quebra em vez de sumir.
          trailing: value(
            hasKey ? song.defaultKey!.trim() : song.originalKey!.trim(),
          ),
          showChevron: false,
        ),
      if (pace.isNotEmpty)
        AppGroupRow(
          title: 'Andamento',
          trailing: value(pace.join(' · ')),
          showChevron: clickBpm != null,
          onTap: clickBpm == null
              ? null
              : () => showMetronomeSheet(
                    context,
                    songId: song.id,
                    title: song.title,
                    bpm: clickBpm,
                    timeSignature: song.timeSignature,
                    saveTeamId: canManage ? teamId : null,
                    onBpmSaved: (_) => ref.invalidate(
                      songProvider((teamId: teamId, songId: song.id)),
                    ),
                  ),
        ),
      if (song.durationSeconds case final seconds?)
        AppGroupRow(
          title: 'Duração',
          trailing: value(formatDuration(seconds)),
          showChevron: false,
        ),
    ];

    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: AppGroup(
        title: 'Detalhes',
        dividerIndent: AppGroup.textIndent,
        children: rows,
      ),
    );
  }
}

/// Cifra, letra, YouTube e Spotify: o que se abre para ensaiar.
///
/// Cifra e letra guardadas abrem no leitor do Pauta.
class _Preparation extends StatelessWidget {
  const _Preparation({required this.song, this.cachedAt, this.manageTeamId});

  final Song song;
  final DateTime? cachedAt;

  /// A equipe, só para quem lidera: libera criar e editar versões da cifra.
  final String? manageTeamId;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          title: 'Preparação',
          padding: EdgeInsets.only(bottom: AppSpacing.sm),
        ),
        SongResourceGrid(
          resources: songResources(
            context,
            chordsUrl: song.chordsUrl,
            lyricsUrl: song.lyricsUrl,
            youtubeUrl: song.youtubeUrl,
            spotifyUrl: song.spotifyUrl,
            onOpenChords: song.hasChords
                ? () => _openLyrics(
                      context,
                      song,
                      chordMode: true,
                      manageTeamId: manageTeamId,
                      cachedAt: cachedAt,
                    )
                : null,
            onOpenLyrics: song.hasLyrics
                // Quem lidera também na letra: é dali que grava o BPM do click.
                ? () => _openLyrics(
                      context,
                      song,
                      cachedAt: cachedAt,
                      manageTeamId: manageTeamId,
                    )
                : null,
          ),
        ),
      ],
    );
  }
}

/// Quando a equipe cantou esta música e em que momentos do culto.
///
/// Os momentos são **lidos das escalas**, e não cadastrados: é o que responde
/// "essa serve para a oferta?" sem ninguém ter precisado dizer isso ao app.
///
/// Fica no fim da tela: é consulta de quem monta o culto. Carregando ou com
/// falha, a seção não aparece — a tela da música é a da cifra e da letra, e o
/// histórico é o complemento.
class _SongHistorySection extends ConsumerWidget {
  const _SongHistorySection({required this.teamId, required this.songId});

  final String teamId;
  final String songId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(songHistoryProvider(teamId)).valueOrNull;
    if (all == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final history = all[songId];
    final now = DateTime.now();

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: AppGroup(
        // Só escalas publicadas que já aconteceram (o que a Ajuda explica).
        title: 'Histórico',
        dividerIndent: AppGroup.textIndent,
        children: history == null
            ? const [
                AppGroupRow(title: 'Ainda não entrou em escala publicada'),
              ]
            : [
                AppGroupRow(
                  title: lastPlayedPhrase(history.lastPlayedAt, now) ??
                      'Ainda não cantada',
                  subtitle: '${timesLabel(history.last6Months)} nos últimos '
                      '6 meses · ${timesLabel(history.playCount)} no total',
                ),
                for (final moment in history.moments.take(4))
                  AppGroupRow(
                    title: moment.displayLabel,
                    trailing: Text(
                      timesLabel(moment.count),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
      ),
    );
  }
}
