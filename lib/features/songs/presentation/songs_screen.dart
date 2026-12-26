import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_elevation.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_badge.dart';
import '../../../shared/widgets/app_choice_bar.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_pressable.dart';
import '../../../shared/widgets/app_skeleton.dart';
import '../../../shared/widgets/app_states.dart';
import '../../../shared/widgets/app_primary_action.dart';
import '../../../shared/widgets/app_menu_item.dart';
import '../../../shared/widgets/song_cover.dart';
import '../../auth/application/auth_controller.dart';
import '../../suggestions/presentation/suggest_song_sheet.dart';
import '../data/song_repository.dart';
import '../domain/song_models.dart';
import '../domain/song_sections.dart';
import 'song_section_marker.dart';
import 'song_theme_picker.dart';
import '../../onboarding/domain/member_tour.dart';
import '../../onboarding/presentation/tour_target.dart';

/// Repertório da equipe.
///
/// O filtro "Novas" é o modo de trabalho desta tela: mostra o que a equipe está
/// aprendendo, e é por ele que a marca se gerencia — a lista fica curta e dá
/// para tirar de uma vez as que a igreja já canta junto, em vez de lembrar de
/// música por música.
///
/// Havia também um filtro "faltando dados", por tom da equipe, hino/cântico e
/// andamento. Saiu a pedido: essas três decisões continuam existindo na edição,
/// mas cobrá-las numa aba não era o jeito desta equipe trabalhar.
class SongsScreen extends ConsumerStatefulWidget {
  const SongsScreen({
    super.key,
    required this.teamId,
    this.archived = false,
    this.initialFilter,
  });

  final String teamId;

  /// O arquivo reaproveita esta tela inteira — busca, linhas, estados vazios.
  /// O que muda é o acervo consultado e o que não faz sentido lá: escolher
  /// entre cânticos e hinos, e adicionar música.
  final bool archived;

  /// A aba em que a tela abre. Nulo é "Cânticos", como sempre foi; o cartão
  /// "Estamos aprendendo" da Home pede "Novas".
  final SongFilter? initialFilter;

  @override
  ConsumerState<SongsScreen> createState() => _SongsScreenState();
}

/// O item do ⋮ que abre a folha de sugestão, e não uma rota.
const _suggest = 'sugerir';

class _SongsScreenState extends ConsumerState<SongsScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  String _search = '';
  late SongFilter _filter = widget.archived
      ? SongFilter.arquivadas
      : (widget.initialFilter ?? SongFilter.canticos);
  Set<String> _themes = {};

  @override
  void didUpdateWidget(covariant SongsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Um link com outra aba (`?aba=novas`) pode chegar a esta tela já montada:
    // no navegador, trocar o endereço reaproveita a página de `/equipe/musicas`
    // que estava embaixo de "saude" ou de uma música. Sem isto, o link abria
    // na aba em que a tela nasceu.
    final pedida = widget.initialFilter;
    if (!widget.archived &&
        pedida != null &&
        pedida != oldWidget.initialFilter) {
      _filter = pedida;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// Sem espera, cada letra digitada viraria uma consulta.
  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _search = value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final query = SongQuery(
      teamId: widget.teamId,
      search: _search,
      filter: _filter,
      themes: _themes,
    );
    final songs = ref.watch(songsProvider(query));
    // Com busca, cada aba diz quantas músicas tem ("Hinos (3)"): o hino
    // procurado em Cânticos parecia não existir.
    final counts = _search.trim().isEmpty
        ? null
        : ref.watch(songTabCountsProvider(query));
    final canManage = ref
            .watch(authControllerProvider)
            .teams
            .where((t) => t.teamId == widget.teamId)
            .firstOrNull
            ?.canManage ??
        false;

    // Um botão por papel (ver o comentário do `floatingActionButton`), no
    // lugar do formato: flutuante no celular, cabeçalho com a barra lateral.
    final principal = widget.archived
        ? null
        : canManage
            ? AppPrimaryAction(
                label: 'Adicionar',
                icon: AppIcons.plus,
                onPressed: () => context.push('/equipe/musicas/nova'),
                wrap: (button) =>
                    TourTarget(id: TourTargetIds.songsAdd, child: button),
              )
            : AppPrimaryAction(
                label: 'Sugerir',
                icon: AppIcons.lightbulb,
                onPressed: () =>
                    showSuggestSongSheet(context, teamId: widget.teamId),
              );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.archived ? 'Arquivadas' : 'Repertório'),
        actions: [
          if (principal?.headerAction(context) case final acao?) acao,
          // No arquivo não há abas: o filtro de temas sobe para a barra em vez
          // de ocupar sozinho uma faixa inteira.
          if (widget.archived)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: SongThemeFilterButton(
                selected: _themes,
                onChanged: (themes) => setState(() => _themes = themes),
              ),
            ),
          // Para quem lidera, sugerir é raro (quem lidera cadastra): vai para
          // o ⋮, junto do arquivo e dos relatórios, e a barra fica só com o
          // título. "Uso" e "Análise" são abas da mesma tela: uma entrada só.
          if (canManage && !widget.archived)
            PopupMenuButton<String>(
              tooltip: 'Mais opções do repertório',
              onSelected: (value) => value == _suggest
                  ? showSuggestSongSheet(context, teamId: widget.teamId)
                  : context.push(value),
              itemBuilder: (_) => [
                appMenuItem(
                  value: _suggest,
                  icon: AppIcons.lightbulb,
                  label: 'Sugerir música',
                ),
                appMenuItem(
                  value: '/equipe/musicas/saude',
                  icon: AppIcons.chartLineUp,
                  label: 'Relatórios',
                ),
                appMenuItem(
                  value: '/equipe/musicas/arquivadas',
                  icon: AppIcons.tray,
                  label: 'Músicas arquivadas',
                ),
              ],
            ),
        ],
      ),
      // Um botão por papel, e não dois na mesma tela: para quem lidera a ação
      // principal do repertório é cadastrar; para quem canta é sugerir -- e o
      // integrante não tinha ação nenhuma aqui.
      floatingActionButton: principal?.fab(context),
      body: SafeArea(
        top: false,
        child: AppContentWidth.wide(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.md,
                  AppSpacing.screenPadding,
                  AppSpacing.md,
                ),
                // `ListenableBuilder` no controlador: o botão de limpar era
                // desenhado a partir de `_searchController.text`, que só era
                // relido quando o `setState` do debounce disparava. Resultado:
                // o X aparecia 350ms depois da primeira letra, e por um
                // instante depois de limpar o campo ele continuava lá.
                child: ListenableBuilder(
                  listenable: _searchController,
                  builder: (context, _) => TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Buscar por nome, artista ou número',
                      prefixIcon: const Icon(AppIcons.magnifyingGlass),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpar busca',
                              icon: const Icon(AppIcons.x),
                              onPressed: () {
                                _searchController.clear();
                                _onSearchChanged('');
                              },
                            ),
                    ),
                  ),
                ),
              ),
              // **Abas e temas numa linha só.** Eram três faixas de controle —
              // busca, abas e a faixa de temas — antes da primeira música. O
              // filtro de temas virou um botão com a contagem ao lado das abas,
              // e a faixa só aparece quando há tema escolhido, para dizer qual
              // e deixar tirar.
              if (!widget.archived)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenPadding,
                  ),
                  child: Row(
                    children: [
                      Flexible(
                        child: AppChoiceBar<SongFilter>(
                          value: _filter,
                          onChanged: (value) =>
                              setState(() => _filter = value),
                          options: [
                            AppChoice(
                              value: SongFilter.canticos,
                              label: songTabLabel(
                                'Cânticos',
                                counts?[SongFilter.canticos],
                              ),
                            ),
                            AppChoice(
                              value: SongFilter.hinos,
                              label: songTabLabel(
                                'Hinos',
                                counts?[SongFilter.hinos],
                              ),
                            ),
                            AppChoice(
                              value: SongFilter.novas,
                              label: songTabLabel(
                                'Novas',
                                counts?[SongFilter.novas],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      // Mesmo relevo e canto do AppChoiceBar ao lado, para não
                      // flutuar solto no papel.
                      Material(
                        color: AppColors.raised(scheme),
                        elevation: AppElevation.touchableElevation,
                        shadowColor: AppColors.raisedShadow(scheme),
                        surfaceTintColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          side: BorderSide(
                            color: AppColors.raisedEdge(scheme),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: SizedBox.square(
                          dimension: AppSpacing.touchTarget,
                          child: SongThemeFilterButton(
                            selected: _themes,
                            onChanged: (themes) =>
                                setState(() => _themes = themes),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_themes.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                SongThemeFilterBar(
                  selected: _themes,
                  showTrigger: false,
                  onChanged: (themes) => setState(() => _themes = themes),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: songs.when(
                  loading: () => const AppListSkeleton(
                    itemCount: 6,
                    leadingBlock: false,
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      0,
                      AppSpacing.screenPadding,
                      AppSpacing.fabClearance,
                    ),
                  ),
                  error: (error, _) => AppErrorState(
                    message: error is ApiException
                        ? error.message
                        : 'Não foi possível carregar o repertório.',
                    onRetry: () => ref.invalidate(songCatalogProvider),
                  ),
                  data: (list) => _SongList(
                    songs: list,
                    teamId: widget.teamId,
                    query: query,
                    filter: _filter,
                    hasSearch: _search.trim().isNotEmpty,
                    themes: _themes,
                    onClearThemes: () => setState(() => _themes = {}),
                    canManage: canManage,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SongList extends ConsumerWidget {
  const _SongList({
    required this.songs,
    required this.teamId,
    required this.query,
    required this.filter,
    required this.hasSearch,
    required this.themes,
    required this.onClearThemes,
    required this.canManage,
  });

  final List<Song> songs;
  final String teamId;
  final SongQuery query;
  final SongFilter filter;
  final bool hasSearch;
  final Set<String> themes;
  final VoidCallback onClearThemes;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (songs.isEmpty) {
      // Com tema marcado, é ELE que explica a lista vazia e é ele que se
      // desfaz — dizer "nenhum cântico" a quem filtrou por "Ceia" descreveria
      // o acervo inteiro e esconderia o que de fato tirou as linhas da tela.
      if (themes.isNotEmpty) {
        return RefreshableMessage(
          onRefresh: () => refreshSongs(ref, query),
          child: AppEmptyState(
            icon: AppIcons.tag,
            title: 'Nada com esses temas',
            message: hasSearch ? 'Tire a busca ou um dos temas.' : null,
            actionLabel: 'Limpar temas',
            onAction: onClearThemes,
          ),
        );
      }

      // A ação só existe quando ela é possível: antes o callback era passado
      // sempre, e só o rótulo era condicional -- um integrante sem permissão
      // via a tela sem saída, e a ação ficava presa a um botão invisível.
      final canAdd = !hasSearch && filter == SongFilter.canticos && canManage;


      return RefreshableMessage(
        onRefresh: () => refreshSongs(ref, query),
        child: AppEmptyState(
          icon: hasSearch
              ? AppIcons.magnifyingGlassMinus
              : AppIcons.musicNotes,
          tone: filter == SongFilter.novas && !hasSearch
              ? AppTone.success
              : AppTone.primary,
          title: hasSearch
              ? 'Nada encontrado'
              : switch (filter) {
                  // Lista vazia aqui é boa notícia, e não um buraco: quer
                  // dizer que a equipe já domina tudo o que canta.
                  SongFilter.novas => 'Nada em aprendizado',
                  SongFilter.hinos => 'Nenhum hino',
                  SongFilter.canticos => 'Nenhum cântico',
                  SongFilter.arquivadas => 'O arquivo está vazio',
                },
          // Com a busca preenchida, a mensagem diz em qual acervo se procurou.
          // Sem isso, quem digita "142" em Cânticos vê "Nada encontrado" e
          // conclui que o hino não existe -- quando ele está na aba do lado.
          message: hasSearch
              ? switch (filter) {
                  SongFilter.canticos => 'Se for hino, veja em Hinos.',
                  SongFilter.hinos => 'Se for cântico, veja em Cânticos.',
                  SongFilter.novas || SongFilter.arquivadas => null,
                }
              : switch (filter) {
                  SongFilter.novas =>
                    'Marque uma música como nova na edição.',
                  SongFilter.hinos => 'Nenhum hino cadastrado nesta equipe.',
                  SongFilter.canticos => canManage
                      ? null
                      : 'As músicas aparecem aqui quando a liderança '
                          'cadastrar.',
                  SongFilter.arquivadas => null,
                },
          actionLabel: canAdd ? 'Adicionar música' : null,
          onAction:
              canAdd ? () => context.push('/equipe/musicas/nova') : null,
        ),
      );
    }

    // Cada trecho (letra, ou centena nos hinos) num cartão, como os grupos
    // do resto do app (12/2026); o marcador fica no papel, acima dele. O
    // `DecoratedSliver` desenha o cartão em volta de uma lista que continua
    // preguiçosa: o acervo tem centenas de músicas, e só se constrói o que
    // aparece. Os marcadores são os mesmos do seletor da escala
    // (`buildSongSections`); na busca não há marcador, e vem um cartão só.
    final sections = <(String?, List<Song>)>[];
    for (final entry in buildSongSections(
      songs,
      filter: filter,
      searching: hasSearch,
    )) {
      switch (entry) {
        case SongSectionHeader(:final label):
          sections.add((label, []));
        case SongSectionItem(:final song):
          if (sections.isEmpty) sections.add((null, []));
          sections.last.$2.add(song);
      }
    }
    // Sem nenhum vídeo na lista, uma coluna só de notas não diz nada.
    final withCovers =
        songs.any((song) => SongCover.thumbnailUrl(song.youtubeUrl) != null);
    final scheme = Theme.of(context).colorScheme;
    final card = BoxDecoration(
      color: scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      border: Border.all(color: scheme.outlineVariant),
    );
    final divider = Divider(
      height: 1,
      thickness: 1,
      // Alinhado ao texto: a coluna de capas fica limpa.
      indent: AppSpacing.lg +
          (withCovers ? _songCoverSize + AppSpacing.md : 0),
      endIndent: AppSpacing.lg,
      color: scheme.outlineVariant,
    );
    const corner = Radius.circular(AppSpacing.radiusLg);
    return RefreshIndicator(
      onRefresh: () => refreshSongs(ref, query),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          for (final (index, (label, items)) in sections.indexed) ...[
            if (label != null)
              SliverToBoxAdapter(
                child: SongSectionMarker(label: label, first: index == 0),
              ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenPadding,
              ),
              sliver: DecoratedSliver(
                decoration: card,
                sliver: SliverList.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => divider,
                  itemBuilder: (_, i) => _SongRow(
                    song: items[i],
                    teamId: teamId,
                    filter: filter,
                    withCover: withCovers,
                    // O realce do toque acompanha o canto do cartão.
                    borderRadius: BorderRadius.vertical(
                      top: i == 0 ? corner : Radius.zero,
                      bottom: i == items.length - 1 ? corner : Radius.zero,
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SliverToBoxAdapter(
            child: SizedBox(height: AppSpacing.fabClearance),
          ),
        ],
      ),
    );
  }
}

/// Tamanho da capa quadrada em cada linha do repertório.
const double _songCoverSize = 44;

/// Uma música na lista do repertório.
///
/// **O tom é uma etiqueta à direita**, como em toda lista de música do app —
/// a escala, a montagem do repertório, o seletor. Era um bloco de 46px à
/// esquerda, que no hino virava o número: dois desenhos para a mesma coluna, e
/// um terceiro desenho de tom só nesta tela.
///
/// No hino o número abre o título ("314 · Estou Seguro"), como na tela da
/// música e como o púlpito anuncia; a sigla do hinário vai para a linha de
/// apoio. O tipo da música só aparece quando não é o da aba: "Cântico" na aba
/// Cânticos repetia o filtro em cada linha.
class _SongRow extends StatelessWidget {
  const _SongRow({
    required this.song,
    required this.teamId,
    required this.filter,
    required this.withCover,
    this.borderRadius,
  });

  final Song song;
  final String teamId;
  final SongFilter filter;
  final bool withCover;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hymnal = song.isHymn ? song.hymnal : null;
    final kindIsTab = (filter == SongFilter.canticos && song.kind == 'SONG') ||
        (filter == SongFilter.hinos && song.kind == 'HYMN');

    final author = [song.artist, song.composer]
        .where((part) => part != null && part.trim().isNotEmpty)
        .firstOrNull;
    final details = [
      if (hymnal != null) hymnal.abbreviation,
      if (author != null) author,
      if (hymnal == null && song.kind != null && !kindIsTab)
        kindLabel(song.kind),
    ].where((part) => part.trim().isNotEmpty).join(' · ');

    return AppPressable(
      onTap: () => context.push('/equipe/musicas/${song.id}'),
      borderRadius: borderRadius,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            if (withCover) ...[
              SongCover(youtubeUrl: song.youtubeUrl, size: _songCoverSize),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          hymnal != null
                              ? '${hymnal.number} · ${song.title}'
                              : song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      // Também fora do filtro "Novas": percorrendo o repertório
                      // inteiro é assim que se lembra do que ainda está sendo
                      // aprendido.
                      if (song.isNew) ...[
                        const SizedBox(width: AppSpacing.sm),
                        const AppBadge(label: 'Nova', tone: AppTone.info),
                      ],
                    ],
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            _KeyBadge(song: song),
          ],
        ),
      ),
    );
  }
}

/// Tom da equipe, à direita, em violeta. Sem ele, o tom da gravação em cinza.
///
/// **Já foi âmbar com lápis em toda música sem tom**, e o acervo inteiro
/// ficou âmbar: "Sem tom definido" em 1.207 de 1.208 músicas. A cor de
/// atenção deixou de significar alguma coisa, e o lápis sugeria ao integrante
/// uma edição que ele não pode fazer. A cobrança do que falta preencher mora
/// em Relatórios › Análise ("Sem tom definido"); aqui fica só a informação.
///
/// O tom da gravação vem em cinza, sem lápis (o lápis saiu em 12/2026: era
/// mais um sinal por linha). **A cor não é o único sinal** (WCAG 1.4.1):
/// cobalto × cinza vem com o `Semantics` dizendo a frase inteira.
///
/// No hino sem tom não aparece nada: o número é o que o identifica.
class _KeyBadge extends StatelessWidget {
  const _KeyBadge({required this.song});

  final Song song;

  @override
  Widget build(BuildContext context) {
    final own = song.defaultKey;
    final recording = song.originalKey;

    if (own != null) {
      return Padding(
        padding: const EdgeInsets.only(left: AppSpacing.sm),
        child: AppBadge(
          label: own,
          tone: AppTone.primary,
          semanticsLabel: 'Tom da equipe: $own',
        ),
      );
    }
    if (song.isHymn) return const SizedBox.shrink();
    // Sem o de vocês e sem o da gravação, não há o que mostrar ao integrante;
    // a quem lidera, a lacuna aparece na Análise.
    if (recording == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.sm),
      child: AppBadge(
        label: recording,
        tone: AppTone.neutral,
        semanticsLabel: 'Tom da gravação: $recording. Sem tom da equipe.',
      ),
    );
  }
}
