import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_date_picker.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_labeled_field.dart';
import '../../../shared/widgets/app_states.dart';
import '../../../shared/widgets/app_submit_button.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../events/data/event_repository.dart';
import '../../events/domain/event_datetime.dart';
import '../../events/domain/event_models.dart';
import '../../songs/data/song_repository.dart';
import '../../songs/domain/song_models.dart';
import '../data/suggestion_repository.dart';
import '../domain/reason_phrases.dart';

/// Abre a folha de sugerir e devolve `true` se alguma coisa foi enviada.
Future<bool> showSuggestSongSheet(
  BuildContext context, {
  required String teamId,
  Song? song,
  DateTime? targetDate,
}) async {
  final enviada = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => SuggestSongSheet(
      teamId: teamId,
      song: song,
      targetDate: targetDate,
    ),
  );
  return enviada ?? false;
}

/// Sugerir uma música para a equipe.
///
/// Três decisões numa tela só: **qual música**, **quando** (opcional) e **por
/// quê** (obrigatório), nesta ordem — a pergunta do porquê muda conforme a
/// data. Os links de onde encontrar a música vêm **depois**, recolhidos: são
/// opcionais, e na frente da justificativa eles empurravam o único campo
/// obrigatório para baixo de três campos de endereço.
class SuggestSongSheet extends ConsumerStatefulWidget {
  const SuggestSongSheet({
    super.key,
    required this.teamId,
    this.song,
    this.targetDate,
  });

  final String teamId;

  /// Já escolhida quando a folha abre de dentro do repertório: a pessoa tocou
  /// numa música e o passo de procurar não existe.
  final Song? song;

  /// Já preenchida quando a folha abre de uma data conhecida.
  final DateTime? targetDate;

  @override
  ConsumerState<SuggestSongSheet> createState() => _SuggestSongSheetState();
}

class _SuggestSongSheetState extends ConsumerState<SuggestSongSheet> {
  final _searchController = TextEditingController();
  final _reasonController = TextEditingController();
  final _titleController = TextEditingController();
  final _artistController = TextEditingController();
  final _lyricsController = TextEditingController();
  final _spotifyController = TextEditingController();
  final _youtubeController = TextEditingController();
  Timer? _debounce;

  /// A escolha feita. Um dos três: música do repertório, resultado do Spotify,
  /// ou texto digitado à mão.
  Song? _song;
  ExternalCandidate? _external;
  bool _manual = false;

  List<Song> _results = [];
  List<ExternalCandidate> _externalResults = [];
  bool _searching = false;
  bool _searched = false;

  DateTime? _date;

  /// Os campos de link abertos. Começam fechados: são opcionais, e quando a
  /// música vem do repertório nem aparecem (os links dela já estão lá).
  bool _linksOpen = false;

  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _song = widget.song;
    _date = widget.targetDate;
    if (_song != null) _preencherLinks(_song!);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _reasonController.dispose();
    _titleController.dispose();
    _artistController.dispose();
    _lyricsController.dispose();
    _spotifyController.dispose();
    _youtubeController.dispose();
    super.dispose();
  }

  bool get _escolhida => _song != null || _external != null || _manual;

  String get _titulo =>
      _song?.title ?? _external?.title ?? _titleController.text.trim();

  String? get _artista =>
      _song?.artist ?? _external?.artist ?? _artistController.text.trim();

  /// O que já se sabe dos links, preenchido sozinho.
  ///
  /// **Preencher é melhor que perguntar**: a URL do Spotify vem pronta da
  /// busca, e os links da música do repertório já estão cadastrados. Os campos
  /// continuam editáveis — o que se evita é pedir de novo o que já se tem.
  void _preencherLinks(Song song) {
    _lyricsController.text = song.chordsUrl ?? song.lyricsUrl ?? '';
    _spotifyController.text = song.spotifyUrl ?? '';
    _youtubeController.text = song.youtubeUrl ?? '';
  }

  void _limparLinks() {
    _lyricsController.clear();
    _spotifyController.clear();
    _youtubeController.clear();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _results = [];
        _externalResults = [];
        _searched = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(value));
  }

  Future<void> _search(String term) async {
    setState(() {
      _searching = true;
      _error = null;
    });

    final repository = ref.read(songRepositoryProvider);
    try {
      // As duas juntas: uma é local e a outra sai para o Spotify. A busca
      // externa é liberada para a equipe inteira -- é o que faz a maioria das
      // sugestões chegar já com artista, em vez de só um título digitado.
      final results = await Future.wait([
        repository.list(widget.teamId, search: term),
        repository.searchExternal(widget.teamId, term),
      ]);
      if (!mounted) return;
      setState(() {
        _results = results[0] as List<Song>;
        _externalResults = results[1] as List<ExternalCandidate>;
        _searched = true;
      });
    } on ApiException catch (error) {
      // Falhar a busca externa não pode esconder o repertório: a lista local
      // vem da mesma chamada, então avisamos e seguimos com o que houver.
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _pickDate() async {
    final hoje = DateTime.now();
    final escolhida = await showAppDatePicker(
      context: context,
      initialDate: _date ?? _proximoDomingo(hoje),
      // Sem passado: o servidor recusa, e oferecer o que vai ser recusado é
      // caminho para erro.
      firstDate: DateTime(hoje.year, hoje.month, hoje.day),
      title: 'Para qual domingo?',
    );
    if (escolhida != null && mounted) setState(() => _date = escolhida);
  }

  Future<void> _send() async {
    final reason = _reasonController.text.trim();
    if (_titulo.isEmpty) {
      setState(() => _error = 'Diga qual é a música.');
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      await ref.read(suggestionRepositoryProvider).create(
            widget.teamId,
            title: _titulo,
            reason: reason.isEmpty ? null : reason,
            songId: _song?.id,
            artist: _artista,
            lyricsUrl: _lyricsController.text.trim(),
            spotifyUrl: _spotifyController.text.trim(),
            youtubeUrl: _youtubeController.text.trim(),
            targetDate: _date,
          );

      // A lista e o selo da aba Equipe precisam enxergar a nova. A família
      // inteira: a lista de trás pode estar em qualquer um dos dois escopos.
      ref.invalidate(suggestionsProvider);
      ref.invalidate(openSuggestionCountProvider);
      ref.invalidate(eventSuggestionsProvider);

      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppSnackBar(
        context,
        'Sugestão enviada. O líder vai ver na hora de montar a escala.',
        tone: AppTone.success,
      );
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          0,
          AppSpacing.screenPadding,
          AppSpacing.xxl,
        ),
        children: [
          Text('Sugerir uma música', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'A equipe inteira pode sugerir. Quem monta a escala vê a sua '
            'sugestão junto com o motivo.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (!_escolhida) ..._buscaDeMusica(theme) else _escolhaFeita(theme),
          if (_escolhida) ...[
            const SizedBox(height: AppSpacing.lg),
            _blocoData(theme),
            const SizedBox(height: AppSpacing.lg),
            _blocoJustificativa(theme),
            // A música do repertório já tem os links dela, e eles vão junto
            // sem ninguém precisar ver os campos.
            if (_song == null) ...[
              const SizedBox(height: AppSpacing.md),
              _blocoLinks(theme),
            ],
          ],
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              _error!,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.error),
            ),
          ],
          if (_escolhida) ...[
            const SizedBox(height: AppSpacing.xl),
            AppSubmitButton(
              label: 'Enviar sugestão',
              icon: AppIcons.paperPlaneRight,
              loading: _sending,
              onPressed: _sending ? null : _send,
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buscaDeMusica(ThemeData theme) {
    return [
      TextField(
        controller: _searchController,
        autofocus: true,
        onChanged: _onSearchChanged,
        textInputAction: TextInputAction.search,
        decoration: const InputDecoration(
          hintText: 'Qual música?',
          helperText: 'Buscamos no repertório da equipe e no Spotify',
          // Sem isto o texto de ajuda ganha uma linha só e termina em "e no…",
          // que é pior do que não ter ajuda nenhuma.
          helperMaxLines: 2,
          prefixIcon: Icon(AppIcons.magnifyingGlass),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      if (_searching)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: AppLoading(),
        ),
      if (_results.isNotEmpty) ...[
        _rotulo(theme, 'No repertório da equipe'),
        for (final song in _results.take(6))
          _ResultRow(
            title: song.title,
            subtitle: song.subtitle,
            onTap: () => setState(() {
              _song = song;
              _preencherLinks(song);
            }),
          ),
        const SizedBox(height: AppSpacing.md),
      ],
      if (_externalResults.isNotEmpty) ...[
        _rotulo(theme, 'No Spotify'),
        for (final candidate in _externalResults.take(6))
          _ResultRow(
            title: candidate.title,
            // Álbum e ano, como no cadastro: "Bondade de Deus — Isaias Saad"
            // aparecia duas vezes igual, e só o disco diz qual versão é.
            subtitle: [
              candidate.artist,
              if (candidate.album case final album? when album.isNotEmpty)
                album,
              if (candidate.year case final year? when year.isNotEmpty) year,
            ].join(' · '),
            onTap: () => setState(() {
              _external = candidate;
              _spotifyController.text = candidate.spotifyUrl;
            }),
          ),
        const SizedBox(height: AppSpacing.md),
      ],
      // A porta de saída existe desde o começo, e não só depois de a busca
      // falhar: uma música do ensaio de ontem pode não estar em lugar nenhum,
      // e obrigar a procurar antes de poder digitar é fazer perder tempo.
      TextButton.icon(
        onPressed: () => setState(() {
          _manual = true;
          _titleController.text = _searchController.text.trim();
        }),
        icon: const Icon(AppIcons.pencilSimple),
        label: Text(
          _searched && _results.isEmpty && _externalResults.isEmpty
              ? 'Não achamos. Digitar o nome à mão'
              : 'Não está aqui? Digitar o nome à mão',
        ),
      ),
    ];
  }

  Widget _escolhaFeita(ThemeData theme) {
    if (_manual && _song == null && _external == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppLabeledField(
            label: 'Nome da música',
            child: TextField(
              controller: _titleController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppLabeledField(
            label: 'Artista (opcional)',
            child: TextField(
              controller: _artistController,
              textCapitalization: TextCapitalization.words,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => setState(() => _manual = false),
              child: const Text('Voltar para a busca'),
            ),
          ),
        ],
      );
    }

    final song = _song;
    return AppCard(
      surface: CardSurface.sunken,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          const Icon(AppIcons.musicNote),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_titulo, style: theme.textTheme.titleSmall),
                if ((_artista ?? '').isNotEmpty)
                  Text(
                    _artista!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (song != null)
                  Text(
                    'Já está no repertório',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          // Só quando a escolha foi feita aqui dentro: aberta a partir de uma
          // música, trocar de música não é o que a pessoa quer.
          if (widget.song == null)
            TextButton(
              onPressed: () => setState(() {
                _song = null;
                _external = null;
                _manual = false;
                // Os links vieram da escolha anterior; mantê-los amarraria a
                // cifra de uma música ao título de outra.
                _limparLinks();
              }),
              child: const Text('Trocar'),
            ),
        ],
      ),
    );
  }

  /// Onde a equipe encontra a música.
  ///
  /// Fica **antes** do porquê e depois da escolha: é o bloco que o Spotify
  /// preenche sozinho, e vê-lo já preenchido é o que faz a pessoa entender
  /// que só falta completar o resto. Os três são opcionais: a letra/cifra já
  /// foi exigida de música fora do repertório e era o degrau que fazia a
  /// pessoa sair da tela atrás de um link e não voltar.
  Widget _blocoLinks(ThemeData theme) {
    final preenchidos = [
      if (_lyricsController.text.trim().isNotEmpty) 'letra ou cifra',
      if (_spotifyController.text.trim().isNotEmpty) 'Spotify',
      if (_youtubeController.text.trim().isNotEmpty) 'YouTube',
    ];

    if (!_linksOpen) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => _linksOpen = true),
          icon: const Icon(AppIcons.link, size: 18),
          label: Text(
            preenchidos.isEmpty
                ? 'Adicionar links (opcional)'
                : 'Links: ${preenchidos.join(', ')}',
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Onde encontrar a música', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        AppLabeledField(
          label: 'Link da letra ou cifra (opcional)',
          child: TextField(
            controller: _lyricsController,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              hintText: 'https://www.cifraclub.com.br/...',
              prefixIcon: Icon(AppIcons.article),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppLabeledField(
          label: 'Spotify (opcional)',
          child: TextField(
            controller: _spotifyController,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              hintText: 'https://open.spotify.com/track/...',
              prefixIcon: Icon(AppIcons.headphones),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppLabeledField(
          label: 'YouTube (opcional)',
          child: TextField(
            controller: _youtubeController,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              hintText: 'https://www.youtube.com/watch?v=...',
              prefixIcon: Icon(AppIcons.playCircle),
            ),
          ),
        ),
      ],
    );
  }

  /// Para quando: chips com as próximas datas, e não um interruptor que abre
  /// um calendário.
  ///
  /// As datas possíveis são conhecidas — as próximas escalas da equipe, que a
  /// agenda já carregou. Sem elas (carregando, ou equipe sem escala marcada),
  /// ficam os próximos domingos. "Outra data…" continua abrindo o calendário
  /// para o culto especial.
  Widget _blocoData(ThemeData theme) {
    final hoje = DateTime.now();
    final inicioDeHoje = DateTime(hoje.year, hoje.month, hoje.day);
    final escalas = ref
            .watch(eventsProvider((widget.teamId, 'upcoming')))
            .valueOrNull
            ?.data ??
        const <Event>[];

    final proximas = <DateTime>[];
    for (final escala in escalas) {
      final local = eventLocalTime(
        escala.startsAt,
        escala.timezone.isEmpty ? 'America/Sao_Paulo' : escala.timezone,
      );
      final dia = DateTime(local.year, local.month, local.day);
      if (dia.isBefore(inicioDeHoje) || proximas.contains(dia)) continue;
      proximas.add(dia);
      if (proximas.length == 3) break;
    }
    if (proximas.isEmpty) {
      final domingo = _proximoDomingo(hoje);
      proximas
        ..add(domingo)
        ..add(domingo.add(const Duration(days: 7)));
    }
    final escolhida = _date;
    final datas = [
      ...proximas,
      if (escolhida != null && !proximas.contains(escolhida)) escolhida,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Para quando?', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            ChoiceChip(
              label: const Text('Repertório'),
              selected: _date == null,
              onSelected: (_) => setState(() => _date = null),
            ),
            for (final data in datas)
              ChoiceChip(
                label: Text(_dataCurta(data)),
                selected: _date == data,
                onSelected: (_) => setState(() => _date = data),
              ),
            ActionChip(
              avatar: const Icon(AppIcons.calendarBlank, size: 18),
              label: const Text('Outra data…'),
              onPressed: _pickDate,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          _date == null
              ? 'Sem data, a sugestão é para o repertório.'
              : 'Para ${_dataLonga(_date!)}.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _blocoJustificativa(ThemeData theme) {
    // A pergunta muda com a data, e isso não é enfeite: se a música JÁ é do
    // repertório e alguém a pede para o domingo 14, "por que entrar no
    // repertório" não faz sentido -- ela já entrou.
    final label = _date == null
        ? 'Por que vale a pena a equipe aprender essa música?'
        : 'Por que essa música nesse domingo?';
    final frases = [
      ...reasonPhrases,
      if (_date != null) ...datedReasonPhrases,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.titleSmall),
        const SizedBox(height: 2),
        Text(
          'Opcional. Toque numa frase ou escreva do seu jeito.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        // O motivo deixou de ser obrigatório: a cobrança fazia a sugestão não
        // chegar. As frases são o meio-termo -- um toque ainda entrega ao
        // líder um argumento, e não só um título.
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final frase in frases)
              FilterChip(
                label: Text(frase),
                selected:
                    containsReasonPhrase(_reasonController.text, frase),
                onSelected: (_) => _alternarFrase(frase),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          key: const ValueKey('sugestao-motivo'),
          controller: _reasonController,
          maxLines: 4,
          maxLength: 500,
          textCapitalization: TextCapitalization.sentences,
          // Os chips acima leem o texto: escrever a frase à mão também os
          // marca.
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'A igreja já canta essa nos cultos de oração...',
          ),
        ),
      ],
    );
  }

  void _alternarFrase(String frase) {
    final texto = toggleReasonPhrase(_reasonController.text, frase);
    setState(() {
      _reasonController.value = TextEditingValue(
        text: texto,
        selection: TextSelection.collapsed(offset: texto.length),
      );
    });
  }

  Widget _rotulo(ThemeData theme, String texto) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Text(
          texto,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
}

/// Uma sugestão encontrada na busca: linha simples, sem cartão em volta.
///
/// Era um cartão com uma linha de lista dentro — a folga dos dois somada, e
/// uma borda por resultado numa lista que se percorre com o polegar.
class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(AppIcons.plus),
      onTap: onTap,
    );
  }
}

/// "Dom 21/9" — a data no espaço de um chip.
String _dataCurta(DateTime date) {
  const dias = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
  return '${dias[date.weekday - 1]} ${date.day}/${date.month}';
}

DateTime _proximoDomingo(DateTime from) {
  final faltam = (DateTime.sunday - from.weekday) % 7;
  return DateTime(from.year, from.month, from.day + (faltam == 0 ? 7 : faltam));
}

const _meses = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

const _diasDaSemana = [
  'segunda',
  'terça',
  'quarta',
  'quinta',
  'sexta',
  'sábado',
  'domingo',
];

String _dataLonga(DateTime date) {
  final dia = _diasDaSemana[date.weekday - 1];
  return '$dia, ${date.day} de ${_meses[date.month - 1]}';
}
