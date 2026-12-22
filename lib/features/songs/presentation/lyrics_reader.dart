import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/metronome/metronome.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/shared_preferences_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_menu_item.dart';
import '../../../shared/widgets/app_states.dart';
import '../../../shared/widgets/cache_stamp_banner.dart';
import '../../auth/application/auth_controller.dart';
import '../../events/data/event_repository.dart';
import '../../events/domain/event_models.dart';
import '../../metronome/presentation/metronome_panel.dart';
import '../data/song_repository.dart';
import '../domain/chord_sheet.dart';
import '../domain/musical_keys.dart';
import '../domain/song_models.dart';
import 'chord_versions.dart';
import 'click_button.dart';
import 'reader_appearance.dart';
import 'reader_bar.dart';
import 'reader_capo.dart';
import '../../../shared/widgets/open_link.dart';

/// O tamanho da letra no modo leitura, guardado no aparelho.
///
/// Quem ensaia com o celular na estante lê de mais longe do que quem lê na
/// mão, e o corpo fixo da letra obrigava a aproximar o aparelho no meio da
/// música. Preferência do aparelho, como o tema: a mesma pessoa quer letra
/// grande no tablet do púlpito e normal no celular.
class LyricsScaleController extends StateNotifier<double> {
  LyricsScaleController(this._prefs) : super(_read(_prefs));

  static const _key = 'lyrics_scale';
  static const min = 0.85;
  static const max = 2.0;
  static const step = 0.15;

  /// Nulo sem armazenamento (testes, navegador sem `localStorage`): aí a
  /// escolha vale só para esta sessão.
  final SharedPreferences? _prefs;

  static double _read(SharedPreferences? prefs) {
    final saved = prefs?.getDouble(_key) ?? 1.0;
    return saved.clamp(min, max);
  }

  bool get canShrink => state > min + 0.001;
  bool get canGrow => state < max - 0.001;

  Future<void> shrink() => _set(state - step);
  Future<void> grow() => _set(state + step);

  /// Pinça: muda na hora e só grava no fim ([commit]), não a cada quadro.
  void preview(double value) => state = value.clamp(min, max);
  Future<void> commit() => _set(state);

  Future<void> _set(double value) async {
    state = value.clamp(min, max);
    try {
      await _prefs?.setDouble(_key, state);
    } catch (_) {
      // Preferência que não gravou vale só para esta sessão.
    }
  }
}

final lyricsScaleProvider =
    StateNotifierProvider<LyricsScaleController, double>((ref) {
  SharedPreferences? prefs;
  try {
    prefs = ref.watch(sharedPreferencesProvider);
  } catch (_) {
    prefs = null;
  }
  return LyricsScaleController(prefs);
});

/// A velocidade da rolagem automática, guardada no aparelho como o tamanho da
/// letra. Poucos níveis, sem BPM: quem está tocando acerta no olho, com um
/// toque, e a música seguinte quase sempre pede a mesma.
class LyricsScrollSpeedController extends StateNotifier<int> {
  LyricsScrollSpeedController(this._prefs)
      : super((_prefs?.getInt(_key) ?? 1).clamp(0, levels.length - 1));

  static const _key = 'lyrics_scroll_speed';

  /// Pixels por segundo com a letra no tamanho normal; a letra maior rola
  /// proporcionalmente mais rápido, para as linhas passarem no mesmo ritmo.
  static const levels = [10.0, 18.0, 28.0, 42.0];

  final SharedPreferences? _prefs;

  /// Pelo controle deslizante do painel da rolagem.
  Future<void> set(int level) async {
    state = level.clamp(0, levels.length - 1);
    try {
      await _prefs?.setInt(_key, state);
    } catch (_) {
      // Preferência que não gravou vale só para esta sessão.
    }
  }
}

final lyricsScrollSpeedProvider =
    StateNotifierProvider<LyricsScrollSpeedController, int>((ref) {
  SharedPreferences? prefs;
  try {
    prefs = ref.watch(sharedPreferencesProvider);
  } catch (_) {
    prefs = null;
  }
  return LyricsScrollSpeedController(prefs);
});

/// O tom da cifra na barra flutuante: o nome do botão e o painel que ele
/// abre no lugar da barra (o painel recebe como fechar).
typedef ReaderKeyControl = ({
  String label,
  String semanticsLabel,
  Widget Function(VoidCallback close) panel,
});

enum _ReaderPanel { none, key, scroll }

/// A lista do leitor, com a barra flutuante embaixo (12/2026): **Tom** (na
/// cifra), **Rolagem**, o click ([click]) e **Opções** ([options]). Tom e
/// Rolagem abrem um painel no lugar da barra. A faixa fina que havia antes
/// ocupava a tela inteira na largura; a barra só aparece enquanto serve.
///
/// A barra some ao tocar na letra ou ao rolar para baixo, e volta com outro
/// toque, no topo e no fim da música (onde se procura a próxima). Com um
/// painel aberto ou com o leitor de tela ligado ela não some.
///
/// A rolagem automática pausa quando a pessoa toca ou arrasta a letra, para
/// no fim e, quando parou no fim, recomeça do topo na música seguinte
/// ([restartKey]). Também rola a letra ao lado do click do culto
/// (`EventClickScreen`).
class AutoScrollList extends ConsumerStatefulWidget {
  const AutoScrollList({
    super.key,
    required this.restartKey,
    required this.children,
    this.keyControl,
    this.click,
    this.options,
    this.onSwipe,
  });

  final Object restartKey;
  final List<Widget> children;
  final ReaderKeyControl? keyControl;

  /// O click da música ([ClickButton]), quando ela tem BPM.
  final Widget? click;

  /// O botão **Opções** ([_ReaderMenu]).
  final Widget? options;

  /// Arrastar a letra para o lado: 1 é a próxima música, −1 a anterior.
  final ValueChanged<int>? onSwipe;

  @override
  ConsumerState<AutoScrollList> createState() => _AutoScrollListState();
}

class _AutoScrollListState extends ConsumerState<AutoScrollList>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  // Criado já: com a barra, a tela pode nem perguntar se está rolando, e o
  // `dispose` não pode ser o primeiro a pedir o ticker.
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }
  Duration _last = Duration.zero;
  bool _ended = false;

  static const _pageDuration = Duration(milliseconds: 250);
  static const _pageFraction = 0.8;

  bool get _playing => _ticker.isActive;

  // Pinça muda o tamanho da letra (12/2026), o mesmo do A−/A+. Pelo Listener,
  // e não por um ScaleGestureRecognizer: este disputaria com a rolagem o
  // arrasto de um dedo só. Aqui só dois dedos contam, e a lista para de rolar
  // enquanto eles estão na tela.
  final _pointers = <int, Offset>{};
  double? _pinchDistance;
  double _pinchScale = 1;

  List<Offset> get _pair => _pointers.values.take(2).toList();

  bool _barShown = true;
  _ReaderPanel _panel = _ReaderPanel.none;

  /// Onde o dedo desceu, enquanto ainda pode ser um toque (um dedo só, sem
  /// arrastar).
  Offset? _tapAt;

  /// Onde o primeiro dedo desceu, e se entrou outro desde então: a pinça
  /// não troca de música.
  Offset? _swipeFrom;
  bool _multiTouch = false;

  // Pelo Listener, e não por um arrasto horizontal na disputa de gestos: a
  // letra é SelectableText, e o arrasto dela, mais fundo na árvore, ganhava.
  // Troca ao soltar, com o dedo bem mais para o lado do que para cima.
  void _swipeEnd(Offset to) {
    final from = _swipeFrom;
    _swipeFrom = null;
    if (from == null || _multiTouch || widget.onSwipe == null) return;
    final delta = to - from;
    if (delta.dx.abs() < 56 || delta.dx.abs() < delta.dy.abs() * 2) return;
    widget.onSwipe!(delta.dx < 0 ? 1 : -1);
  }

  void _tapped() => setState(() {
        switch (_panel) {
          case _ReaderPanel.key:
            _panel = _ReaderPanel.none;
            _barShown = true;
          case _ReaderPanel.scroll:
            // O toque já pausou a rolagem; o painel fica para retomar.
            break;
          case _ReaderPanel.none:
            _barShown = !_barShown;
        }
      });

  /// Rolar para baixo esconde a barra; o topo e o fim a trazem de volta.
  /// Subir no meio da música não muda nada.
  bool _onScroll(ScrollUpdateNotification note) {
    if (note.depth != 0) return false;
    final metrics = note.metrics;
    final edge = metrics.pixels <= metrics.minScrollExtent + 1 ||
        metrics.pixels >= metrics.maxScrollExtent - 1;
    final shown = edge || ((note.scrollDelta ?? 0) > 0 ? false : _barShown);
    if (shown != _barShown) setState(() => _barShown = shown);
    return false;
  }

  void _openScroll() => setState(() {
        _panel = _ReaderPanel.scroll;
        _start();
      });

  void _closePanel() {
    _stop();
    setState(() {
      _panel = _ReaderPanel.none;
      _barShown = true;
    });
  }

  void _pinchStart() {
    final pair = _pair;
    _pinchDistance = (pair[0] - pair[1]).distance;
    _pinchScale = ref.read(lyricsScaleProvider);
  }

  void _pointerDown(PointerDownEvent event) {
    _stop();
    _pointers[event.pointer] = event.localPosition;
    _tapAt = _pointers.length == 1 ? event.localPosition : null;
    _multiTouch = _pointers.length > 1;
    if (!_multiTouch) _swipeFrom = event.localPosition;
    if (_pointers.length == 2) setState(_pinchStart);
  }

  void _pointerMove(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.localPosition;
    if (_tapAt case final at?
        when (event.localPosition - at).distance > kTouchSlop) {
      _tapAt = null;
    }
    final start = _pinchDistance;
    if (start == null || start < 1) return;
    final pair = _pair;
    final before = ref.read(lyricsScaleProvider);
    ref
        .read(lyricsScaleProvider.notifier)
        .preview(_pinchScale * (pair[0] - pair[1]).distance / start);
    final after = ref.read(lyricsScaleProvider);
    if (after == before || !_scroll.hasClients) return;
    // A linha entre os dedos fica onde está, em vez de a letra crescer a
    // partir do topo e levar a pessoa para outra estrofe.
    final focal = (pair[0].dy + pair[1].dy) / 2;
    _scroll.jumpTo(
      math.max(0, (_scroll.position.pixels + focal) * after / before - focal),
    );
  }

  void _pointerUp(PointerEvent event) {
    final known = _pointers.remove(event.pointer) != null;
    if (known && event is PointerUpEvent && _tapAt != null) _tapped();
    if (known && _pointers.isEmpty) {
      event is PointerUpEvent
          ? _swipeEnd(event.localPosition)
          : _swipeFrom = null;
    }
    _tapAt = null;
    if (!known || _pinchDistance == null) return;
    ref.read(lyricsScaleProvider.notifier).commit();
    // Com um terceiro dedo ainda há par: a conta recomeça dele.
    setState(() {
      if (_pointers.length >= 2) {
        _pinchStart();
      } else {
        _pinchDistance = null;
      }
    });
  }

  void pageDown({VoidCallback? onEnd}) {
    if (!_scroll.hasClients) return;
    _stop();
    final position = _scroll.position;
    if (position.pixels >= position.maxScrollExtent - 1.0) {
      onEnd?.call();
      return;
    }
    final target = math.min(
      position.pixels + position.viewportDimension * _pageFraction,
      position.maxScrollExtent,
    );
    // O fim da lista é estimado até o último item ser desenhado. Quando ele
    // sai mais curto no meio da animação, a lista parava além do fim, sem
    // voltar sozinha (visto com o "Próxima: …" no fim da música).
    _scroll
        .animateTo(target, duration: _pageDuration, curve: AppMotion.standard)
        .whenComplete(() {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (_scroll.position.pixels > end) _scroll.jumpTo(end);
    });
  }

  void pageUp() {
    if (!_scroll.hasClients) return;
    _stop();
    final position = _scroll.position;
    if (position.pixels <= position.minScrollExtent + 1.0) return;
    final target = math.max(
      position.pixels - position.viewportDimension * _pageFraction,
      position.minScrollExtent,
    );
    _scroll.animateTo(
      target,
      duration: _pageDuration,
      curve: AppMotion.standard,
    );
  }

  void _start() {
    _ended = false;
    _last = Duration.zero;
    _ticker.start();
  }

  void _stop({bool ended = false}) {
    if (!_playing) return;
    _ticker.stop();
    setState(() => _ended = ended);
  }

  void _tick(Duration elapsed) {
    // Teto no passo: voltar de outro app não dá um salto pelo tempo fora.
    final seconds = math.min((elapsed - _last).inMicroseconds / 1e6, 0.1);
    _last = elapsed;
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    if (position.pixels >= position.maxScrollExtent) return _stop(ended: true);
    final speed = LyricsScrollSpeedController
            .levels[ref.read(lyricsScrollSpeedProvider)] *
        ref.read(lyricsScaleProvider);
    _scroll.jumpTo(
      math.min(position.pixels + speed * seconds, position.maxScrollExtent),
    );
  }

  @override
  void didUpdateWidget(AutoScrollList old) {
    super.didUpdateWidget(old);
    if (old.restartKey == widget.restartKey) return;
    // A lista nova já nasce no topo (a chave dela muda junto), e o topo
    // mostra a barra.
    _barShown = true;
    if (_ended) _start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Sem cifra para transpor (a música ainda carregando, ou sem cifra), o
    // painel do tom dá lugar à barra; volta sozinho na música que tiver.
    final panel = _panel == _ReaderPanel.key && widget.keyControl == null
        ? _ReaderPanel.none
        : _panel;
    final showBar = _barShown ||
        panel != _ReaderPanel.none ||
        MediaQuery.accessibleNavigationOf(context);

    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: _onScroll,
            child: Listener(
              onPointerDown: _pointerDown,
              onPointerMove: _pointerMove,
              onPointerUp: _pointerUp,
              onPointerCancel: _pointerUp,
              onPointerSignal: (_) => _stop(),
              child: ListView(
                key: ValueKey(widget.restartKey),
                controller: _scroll,
                physics: _pinchDistance == null
                    ? null
                    : const NeverScrollableScrollPhysics(),
                // Margem menor que a das outras telas (24): cada coluna a
                // mais é uma linha de cifra que deixa de quebrar em duas; com
                // 12 a letra encostava na borda. Embaixo, o lugar da barra:
                // no fim da música ela aparece.
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.fabClearance,
                ),
                children: widget.children,
              ),
            ),
          ),
        ),
        Positioned(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: AppSpacing.md,
          child: IgnorePointer(
            ignoring: !showBar,
            child: ExcludeFocus(
              excluding: !showBar,
              child: ExcludeSemantics(
                excluding: !showBar,
                child: AnimatedSlide(
                  offset: showBar ? Offset.zero : const Offset(0, 1.5),
                  duration: AppMotion.normal,
                  curve: AppMotion.standard,
                  child: AnimatedOpacity(
                    opacity: showBar ? 1 : 0,
                    duration: AppMotion.normal,
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: AppMotion.fast,
                        child: switch (panel) {
                          _ReaderPanel.none => _bar(),
                          _ReaderPanel.key => ConstrainedBox(
                              key: const ValueKey(_ReaderPanel.key),
                              constraints:
                                  const BoxConstraints(maxWidth: 440),
                              child: ReaderFloatingSurface(
                                child: widget.keyControl!.panel(
                                  () => setState(() {
                                    _panel = _ReaderPanel.none;
                                    _barShown = true;
                                  }),
                                ),
                              ),
                            ),
                          _ReaderPanel.scroll => _scrollPanel(),
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bar() {
    final keyControl = widget.keyControl;
    return ReaderFloatingSurface(
      key: const ValueKey(_ReaderPanel.none),
      // Texto grande demais para a largura: a barra encolhe, não corta.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (keyControl != null)
              ReaderBarItem(
                icon: AppIcons.arrowsDownUp,
                label: keyControl.label,
                semanticsLabel: keyControl.semanticsLabel,
                onPressed: () => setState(() => _panel = _ReaderPanel.key),
              ),
            ReaderBarItem(
              icon: AppIcons.arrowCircleDown,
              label: 'Rolagem',
              tooltip: 'Rolar sozinho',
              onPressed: _openScroll,
            ),
            if (widget.click != null) widget.click!,
            if (widget.options != null) widget.options!,
          ],
        ),
      ),
    );
  }

  /// Tocar e pausar, a velocidade e o fechar, que para a rolagem.
  Widget _scrollPanel() {
    final scheme = Theme.of(context).colorScheme;
    final speed = ref.watch(lyricsScrollSpeedProvider);
    final levels = LyricsScrollSpeedController.levels.length;
    return ConstrainedBox(
      key: const ValueKey(_ReaderPanel.scroll),
      constraints: const BoxConstraints(maxWidth: 440),
      child: ReaderFloatingSurface(
        child: Row(
          children: [
            IconButton(
              style: IconButton.styleFrom(
                backgroundColor: scheme.primary,
                foregroundColor: scheme.onPrimary,
              ),
              tooltip: _playing ? 'Pausar a rolagem' : 'Rolar sozinho',
              onPressed: () => _playing ? _stop() : setState(_start),
              icon: Icon(_playing ? AppIcons.pause : AppIcons.play),
            ),
            Expanded(
              child: Slider(
                value: speed.toDouble(),
                max: levels - 1.0,
                divisions: levels - 1,
                inactiveColor: scheme.primaryContainer,
                label: 'Velocidade ${speed + 1}',
                semanticFormatterCallback: (value) =>
                    'Velocidade da rolagem: ${value.round() + 1} de $levels',
                onChanged: (value) => ref
                    .read(lyricsScrollSpeedProvider.notifier)
                    .set(value.round()),
              ),
            ),
            IconButton(
              tooltip: 'Fechar a rolagem',
              onPressed: _closePanel,
              icon: const Icon(AppIcons.x),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mantém a tela ligada enquanto estiver montado.
///
/// A letra aberta é o momento em que o celular está na estante, longe da mão:
/// a tela apagando no meio da estrofe é o motivo de a equipe imprimir a letra.
/// Falhar em ligar (navegador sem a API, permissão negada) não impede nada — a
/// letra continua na tela, só sem a garantia.
class KeepScreenOn extends StatefulWidget {
  const KeepScreenOn({super.key, required this.child});

  final Widget child;

  @override
  State<KeepScreenOn> createState() => _KeepScreenOnState();
}

class _KeepScreenOnState extends State<KeepScreenOn> {
  @override
  void initState() {
    super.initState();
    _set(true);
  }

  @override
  void dispose() {
    _set(false);
    super.dispose();
  }

  Future<void> _set(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (_) {
      // Sem a API, a tela segue o tempo do aparelho.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A− e A+ da folha de aparência, com o tamanho atual entre eles.
class LyricsFontButtons extends ConsumerWidget {
  const LyricsFontButtons({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scale = ref.watch(lyricsScaleProvider);
    final controller = ref.read(lyricsScaleProvider.notifier);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: 'Diminuir a letra',
          icon: const Icon(AppIcons.magnifyingGlassMinus),
          onPressed: controller.canShrink ? controller.shrink : null,
        ),
        SizedBox(
          width: 64,
          child: Text(
            '${(scale * 100).round()}%',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton.outlined(
          tooltip: 'Aumentar a letra',
          icon: const Icon(AppIcons.magnifyingGlassPlus),
          onPressed: controller.canGrow ? controller.grow : null,
        ),
      ],
    );
  }
}

/// O texto da letra no corpo de leitura, no tamanho escolhido.
class LyricsText extends ConsumerWidget {
  const LyricsText({super.key, required this.lyrics});

  final String lyrics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scale = ref.watch(lyricsScaleProvider);
    final base = Theme.of(context).textTheme.bodyLarge;

    return SelectableText(
      lyrics.trim(),
      style: base?.copyWith(
        height: 1.5,
        fontSize: (base.fontSize ?? 16) * scale,
      ),
    );
  }
}

/// O destino só passa a ser o tom escrito quando a pessoa move o controle.
String? _readerTarget(String? initialKey, String? writtenKey, int? steps) {
  final initial = normalizeMusicalKey(initialKey);
  if (steps == null) return initial;
  final base = initial ?? normalizeMusicalKey(writtenKey);
  return base == null ? null : shiftMusicalKey(base, steps);
}

/// O tom sobre o qual o −/+ conta: o mesmo `base` de [_readerTarget].
String? _stepsBase(String? initialKey, String? writtenKey) =>
    normalizeMusicalKey(initialKey) ?? normalizeMusicalKey(writtenKey);

/// O alto do leitor tem só o título (e, no modo culto, anterior e próxima).
/// O tom, a rolagem, o click e o ⋮ — que virou **Opções** — moram na barra
/// flutuante de baixo (12/2026), que some enquanto se lê ([AutoScrollList]).
enum _ReaderMenuAction { metronome, chordVersion, appearance, site }

class _ReaderMenu extends ConsumerWidget {
  const _ReaderMenu({
    required this.url,
    required this.onMetronome,
    required this.chordVersion,
  });

  final String? url;
  final VoidCallback? onMetronome;
  final ({String label, VoidCallback open})? chordVersion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // O click só onde há motor, como o botão dele na barra.
    final metronome = (ref.watch(metronomeSupportedProvider).valueOrNull ??
            false)
        ? onMetronome
        : null;
    final site = url?.trim().isNotEmpty ?? false;

    return PopupMenuButton<_ReaderMenuAction>(
      tooltip: 'Mais opções da leitura',
      borderRadius: ReaderBarItem.radius,
      child: const ReaderBarItem(
        icon: AppIcons.slidersHorizontal,
        label: 'Opções',
      ),
      onSelected: (action) => switch (action) {
        _ReaderMenuAction.metronome => metronome?.call(),
        _ReaderMenuAction.chordVersion => chordVersion?.open(),
        _ReaderMenuAction.appearance => showReaderAppearanceSheet(
            context,
            fontButtons: const LyricsFontButtons(),
          ),
        // O link pode sumir com o menu aberto (a música acabou de carregar).
        _ReaderMenuAction.site =>
          site ? openExternalLink(context, url!.trim()) : null,
      },
      itemBuilder: (_) => [
        if (metronome != null)
          appMenuItem(
            value: _ReaderMenuAction.metronome,
            icon: AppIcons.metronome,
            label: 'Metrônomo',
          ),
        if (chordVersion != null)
          appMenuItem(
            value: _ReaderMenuAction.chordVersion,
            icon: AppIcons.stack,
            label: chordVersion!.label,
          ),
        appMenuItem(
          value: _ReaderMenuAction.appearance,
          icon: AppIcons.palette,
          label: 'Aparência da leitura',
        ),
        if (site)
          appMenuItem(
            value: _ReaderMenuAction.site,
            icon: AppIcons.arrowSquareOut,
            label: 'Abrir no site',
          ),
      ],
    );
  }
}

/// O botão **Tom** da barra e o painel dele: meio tom para baixo e para
/// cima, os doze tons para ir direto, voltar ao combinado e o capotraste.
/// Tudo só para esta pessoa; quem lidera grava pelo "Usar … para todos".
ReaderKeyControl _keyControl({
  required String currentKey,
  required int capo,
  required ValueChanged<int> onStep,
  required VoidCallback? onReset,
  required VoidCallback onCapo,
}) {
  final hasCapo = capo > 0;
  final spoken = musicalKeySpokenLabel(currentKey);
  return (
    // Com capo, a barra diz a casa e o que soa: é o que se confere antes de
    // tocar.
    label: hasCapo ? 'Capo $capo · soa $currentKey' : 'Tom $currentKey',
    semanticsLabel: hasCapo
        ? 'Tom: capotraste na $capoª casa, soa $spoken'
        : 'Tom: $spoken',
    panel: (close) => _KeyPanel(
          currentKey: currentKey,
          capo: capo,
          onStep: onStep,
          onReset: onReset,
          onCapo: onCapo,
          onClose: close,
        ),
  );
}

class _KeyPanel extends StatelessWidget {
  const _KeyPanel({
    required this.currentKey,
    required this.capo,
    required this.onStep,
    required this.onReset,
    required this.onCapo,
    required this.onClose,
  });

  final String currentKey;
  final int capo;
  final ValueChanged<int> onStep;
  final VoidCallback? onReset;
  final VoidCallback onCapo;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Na grafia de costume, maior ou menor como a música: D, Eb, F#; Bbm.
    final keys = [
      for (var step = 0; step < 12; step++)
        shiftMusicalKey(isMinorKey(currentKey) ? 'Cm' : 'C', step),
    ];
    Widget key(String name) {
      final distance =
          (musicalKeyPitch(name) - musicalKeyPitch(currentKey)) % 12;
      final selected = distance == 0;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              backgroundColor: selected ? scheme.primary : null,
              foregroundColor: selected ? scheme.onPrimary : scheme.onSurface,
            ),
            onPressed: selected
                ? null
                // O caminho mais curto até o tom: subir 7 é descer 5.
                : () => onStep(distance > 6 ? distance - 12 : distance),
            child: Text(
              name,
              semanticsLabel: musicalKeySpokenLabel(name),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Voltar ao tom combinado',
              onPressed: onReset,
              icon: const Icon(AppIcons.arrowCounterClockwise),
            ),
            Expanded(
              child: Tooltip(
                message: 'Baixar meio tom',
                child: TextButton(
                  onPressed: () => onStep(-1),
                  child: const Text('−½ tom'),
                ),
              ),
            ),
            Expanded(
              child: Tooltip(
                message: 'Subir meio tom',
                child: TextButton(
                  onPressed: () => onStep(1),
                  child: const Text('+½ tom'),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Fechar o tom',
              onPressed: onClose,
              icon: const Icon(AppIcons.caretDown),
            ),
          ],
        ),
        Row(children: [for (final name in keys.take(6)) key(name)]),
        Row(children: [for (final name in keys.skip(6)) key(name)]),
        Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1,
          child: Tooltip(
            message: 'Capotraste',
            child: TextButton.icon(
              onPressed: onCapo,
              icon: const Icon(AppIcons.guitar),
              label: Text(
                capo > 0
                    ? 'Capotraste na $capoª casa · soa $currentKey'
                    : 'Capotraste',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// O título da música e uma linha de detalhes, no lugar do título grande com
/// divisória: o leitor é para tocar, e o que importa é a primeira estrofe
/// aparecer sem rolar.
List<Widget> _readerHeader(
  BuildContext context,
  String title,
  String details, {
  String? myNote,
  String? scheduleNote,
}) {
  final theme = Theme.of(context);
  final notes = [
    if (scheduleNote?.trim() case final text? when text.isNotEmpty)
      (text: text, semantics: 'Minha anotação nesta escala'),
    if (myNote?.trim() case final text? when text.isNotEmpty)
      (text: text, semantics: 'Minha anotação'),
  ];
  return [
    Text(
      title,
      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    ),
    if (details.isNotEmpty)
      Text(
        details,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    // As anotações pessoais — a desta escala e a da página da música —, em
    // cobalto: são sobre você, como o resto do app marca.
    for (final note in notes) ...[
      const SizedBox(height: AppSpacing.xs),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              AppIcons.notePencil,
              size: 16,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              note.text,
              semanticsLabel: '${note.semantics}: ${note.text}',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.primary),
            ),
          ),
        ],
      ),
    ],
    const SizedBox(height: AppSpacing.lg),
  ];
}

/// "Versão da cifra: Original" nas Opções do leitor. Aparece quando há versões, ou
/// para quem lidera ([manageTeamId]) poder criar a primeira.
({String label, VoidCallback open})? _chordVersionAction(
  BuildContext context,
  WidgetRef ref, {
  required Song? song,
  required String? selectedId,
  required String? manageTeamId,
  required void Function(String? versionId, Song song) onPicked,
}) {
  if (song == null ||
      !song.hasChords ||
      (song.chordVersions.isEmpty && manageTeamId == null)) {
    return null;
  }
  return (
    label:
        'Versão da cifra: ${song.chordVersion(selectedId)?.name ?? 'Original'}',
    open: () async {
      final picked = await showChordVersionPicker(
        context,
        ref,
        song: song,
        selectedId: selectedId,
        teamId: manageTeamId,
      );
      if (picked != null) onPicked(picked.versionId, picked.song);
    },
  );
}

/// O leitor com o fundo que a pessoa escolheu (ou o escuro/claro do app).
class ReaderThemed extends ConsumerWidget {
  const ReaderThemed({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(readerAppearanceProvider).palette;
    // "Do app": o leitor fica com o fundo de sempre; só os acordes mudam.
    // Sempre um Theme, também no "Do app": trocar de forma a árvore remontava
    // o leitor inteiro (perdia a rolagem, o tom e o painel aberto) e quebrava
    // a semântica com a folha de aparência aberta por cima.
    return Theme(
      data: chosen == null ? Theme.of(context) : readerTheme(chosen),
      child: child,
    );
  }
}

enum _ReaderKeyAction {
  pageDown,
  scrollDown,
  pageUp,
  nextSong,
  previousSong,
}

class _ReaderKeyIntent extends Intent {
  const _ReaderKeyIntent(this.action);

  final _ReaderKeyAction action;
}

/// Evita comer setas e espaço quando um campo editável está focado; o
/// `SelectableText` da letra é só leitura e segue respondendo ao pedal.
bool _isEditableTextFocused() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  final editable = context.widget is EditableText
      ? context.widget as EditableText
      : context.findAncestorWidgetOfExactType<EditableText>();
  return editable != null && !editable.readOnly;
}

class _ReaderKeyCallbackAction extends Action<_ReaderKeyIntent> {
  _ReaderKeyCallbackAction(this._handler);

  final VoidCallback? Function(_ReaderKeyAction action) _handler;

  @override
  bool isEnabled(_ReaderKeyIntent intent) =>
      !_isEditableTextFocused() && _handler(intent.action) != null;

  @override
  Object? invoke(_ReaderKeyIntent intent) {
    _handler(intent.action)?.call();
    return null;
  }
}

/// Pedal Bluetooth (AirTurn, PageFlip) e teclado no leitor.
class _ReaderShortcuts extends StatelessWidget {
  const _ReaderShortcuts({
    required this.onPageDown,
    required this.onScrollDown,
    required this.onPageUp,
    this.onNextSong,
    this.onPreviousSong,
    required this.child,
  });

  final VoidCallback onPageDown;
  final VoidCallback onScrollDown;
  final VoidCallback onPageUp;
  final VoidCallback? onNextSong;
  final VoidCallback? onPreviousSong;
  final Widget child;

  static const _shortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.pageDown):
        _ReaderKeyIntent(_ReaderKeyAction.pageDown),
    SingleActivator(LogicalKeyboardKey.arrowDown):
        _ReaderKeyIntent(_ReaderKeyAction.scrollDown),
    SingleActivator(LogicalKeyboardKey.space):
        _ReaderKeyIntent(_ReaderKeyAction.scrollDown),
    SingleActivator(LogicalKeyboardKey.pageUp):
        _ReaderKeyIntent(_ReaderKeyAction.pageUp),
    SingleActivator(LogicalKeyboardKey.arrowUp):
        _ReaderKeyIntent(_ReaderKeyAction.pageUp),
    SingleActivator(LogicalKeyboardKey.arrowRight, includeRepeats: false):
        _ReaderKeyIntent(_ReaderKeyAction.nextSong),
    SingleActivator(LogicalKeyboardKey.arrowLeft, includeRepeats: false):
        _ReaderKeyIntent(_ReaderKeyAction.previousSong),
  };

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: _shortcuts,
      child: Actions(
        actions: <Type, Action<Intent>>{
          _ReaderKeyIntent: _ReaderKeyCallbackAction(
            (action) => switch (action) {
              _ReaderKeyAction.pageDown => onPageDown,
              _ReaderKeyAction.scrollDown => onScrollDown,
              _ReaderKeyAction.pageUp => onPageUp,
              _ReaderKeyAction.nextSong => onNextSong,
              _ReaderKeyAction.previousSong => onPreviousSong,
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: child,
        ),
      ),
    );
  }
}

final _noLyrics = RegExp(r'^[\s|()x\d]*$');

class ChordSheetView extends ConsumerWidget {
  const ChordSheetView({
    super.key,
    required this.chords,
    required this.sourceKey,
    required this.targetKey,
    this.chordsUrl,
    this.baseChords,
  });

  /// A cifra original, quando [chords] é uma versão: as linhas que a versão
  /// mudou ganham uma barra à esquerda.
  final String? baseChords;

  final String? chords;
  final String? sourceKey;
  final String? targetKey;
  final String? chordsUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scale = ref.watch(lyricsScaleProvider);
    final appearance = ref.watch(readerAppearanceProvider);
    final chordColor = appearance.chordColor;
    // O grau é do tom que está na tela; sem tom conhecido, ficam as notas.
    final degreeKey = appearance.degrees ? targetKey ?? sourceKey : null;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final base = theme.textTheme.bodyLarge!;
    // Entrelinha curta, para rolar menos, mas não colada: com 1,15 e 1,3 o
    // acorde encostava na letra de cima (12/2026).
    final lyricsStyle = base.copyWith(
      fontSize: base.fontSize! * scale,
      height: 1.45,
      color: scheme.onSurface,
    );
    final chordStyle = lyricsStyle.copyWith(
      color: chordColor.on(theme.brightness),
      fontWeight: FontWeight.w800,
      height: 1.3,
    );

    if (chords?.trim().isEmpty ?? true) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('A cifra desta música ainda não foi guardada no Pauta.'),
          if (chordsUrl?.trim().isNotEmpty ?? false)
            TextButton(
              onPressed: () => openExternalLink(context, chordsUrl!),
              child: const Text('Abrir no site'),
            ),
        ],
      );
    }
    // A arrumação também na leitura: corrige a cifra já guardada sem passar
    // pelo formulário (acorde em linha própria, "Aº", caractere invisível).
    final written = normalizeChordSheet(chords!);
    final sheet = transposeChordSheet(written, sourceKey, targetKey);
    final newline = RegExp(r'\r\n?|\n');
    final original = baseChords == null
        ? null
        : {
            for (final line in normalizeChordSheet(baseChords!).split(newline))
              line.trim(),
          };
    // Comparado antes de transpor: a transposição não mexe no número de linhas.
    final changed = [
      for (final line in written.split(newline))
        original != null &&
            line.trim().isNotEmpty &&
            !original.contains(line.trim()),
    ];
    final lines = parseChordSheet(sheet);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Uma linha discreta, e não um cartão: o tom já está na barra.
        if (normalizeMusicalKey(sourceKey) == null ||
            normalizeMusicalKey(targetKey) == null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              sourceKey?.trim().isNotEmpty == true
                  ? 'A cifra está como foi escrita, em $sourceKey.'
                  : 'O tom em que a cifra foi escrita não foi informado.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final (i, line) in lines.indexed)
          _changedMark(
            original != null,
            changed[i],
            scheme.primary,
            _chordLine(
              [
                for (final s in line)
                  (
                    chord: s.chord == null
                        ? null
                        : chordDegree(s.chord!, degreeKey),
                    text: s.text,
                  ),
              ],
              lyricsStyle,
              chordStyle,
              scheme.onSurfaceVariant,
              AppColors.sectionLabel(scheme),
            ),
          ),
      ],
    );
  }

  /// Numa versão, a barra marca a linha alterada; as outras recebem o mesmo
  /// recuo, para a cifra não dançar.
  Widget _changedMark(bool versioned, bool changed, Color color, Widget line) {
    if (!versioned) return line;
    return Semantics(
      label: changed ? 'Linha alterada nesta versão' : null,
      child: Container(
        padding: const EdgeInsets.only(left: AppSpacing.sm),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              width: 3,
              color: changed ? color : Colors.transparent,
            ),
          ),
        ),
        child: line,
      ),
    );
  }

  Widget _chordLine(
    List<ChordSegment> line,
    TextStyle lyricsStyle,
    TextStyle chordStyle,
    Color labelColor,
    Color sectionColor,
  ) {
    final text = line.map((s) => s.text).join();
    final sectionStyle = lyricsStyle.copyWith(
      fontWeight: FontWeight.w700,
      color: sectionColor,
    );
    if (!line.any((s) => s.chord != null)) {
      if (isChordSectionLabel(text)) {
        return Semantics(
          header: true,
          child: Text(_displaySectionLabel(text), style: sectionStyle),
        );
      }
      return Text(text, style: lyricsStyle);
    }

    // Intro, solo, "Intro: D A | Bm x2": sem letra embaixo, tudo numa linha só.
    // Verso com o acorde só no fim ("Em santidade servirei [F#m]") é verso:
    // antes do primeiro acorde, só rótulo ou nada.
    final lead = line.first.chord == null ? line.first.text.trim() : '';
    final instrumental = (_noLyrics.hasMatch(lead) ||
            isChordSectionLabel(lead) ||
            (lead.startsWith('(') && lead.endsWith(')'))) &&
        line
            .where((s) => s.chord != null)
            .every((s) => _noLyrics.hasMatch(s.text));
    if (!instrumental) {
      return Semantics(
        container: true,
        excludeSemantics: true,
        label: text,
        child: _ChordLyricLine(
          words: _chordWords(line),
          lyricsStyle: lyricsStyle,
          sectionStyle: sectionStyle,
          chordStyle: chordStyle,
        ),
      );
    }
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: line.expand((s) => [s.chord, s.text.trim()]).nonNulls.join(' '),
      child: Wrap(
        spacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final s in line) ...[
            if (s.chord != null) Text(s.chord!, style: chordStyle),
            if (s.text.trim().isNotEmpty)
              Text(
                isChordSectionLabel(s.text)
                    ? _displaySectionLabel(s.text)
                    : s.text.trim(),
                style: isChordSectionLabel(s.text)
                    ? sectionStyle
                    : lyricsStyle.copyWith(color: labelColor),
              ),
          ],
        ],
      ),
    );
  }
}

/// Exibe "[Verso 1]" como "Verso 1" só na tela; o texto guardado e o parser
/// continuam com os colchetes.
String _displaySectionLabel(String text) {
  final trimmed = text.trim();
  if (trimmed.length > 2 &&
      trimmed.startsWith('[') &&
      trimmed.endsWith(']') &&
      !trimmed.substring(1, trimmed.length - 1).contains('[')) {
    return trimmed.substring(1, trimmed.length - 1).trim();
  }
  return trimmed;
}

typedef _Word = ({String text, List<(int, String)> chords});

final _wordPattern = RegExp(r'^\s+|\S+\s*');

/// O verso em palavras, cada uma com os acordes que caem nela (e a posição
/// dentro dela). A quebra de linha e a folga dos acordes juntos ficam entre
/// palavras: "de[D/F#]e[E/G#]res" mostrava "d eres" com a coluna de cada
/// acorde abrindo a palavra ("Sou Feliz", 12/2026).
List<_Word> _chordWords(List<ChordSegment> line) {
  final text = line.map((s) => s.text).join();
  final chords = <(int, String)>[];
  var offset = 0;
  for (final s in line) {
    if (s.chord != null) chords.add((offset, s.chord!));
    offset += s.text.length;
  }
  final spans = [
    for (final m in _wordPattern.allMatches(text)) (m.start, m.end),
  ];
  if (spans.isEmpty) spans.add((0, text.length));
  // Acordes e palavras vêm em ordem: uma passada só, com o índice seguindo.
  final words = <_Word>[];
  var c = 0;
  for (final (i, (start, end)) in spans.indexed) {
    final last = i == spans.length - 1;
    final mine = <(int, String)>[];
    // O acorde depois do fim do verso fica na última palavra.
    while (c < chords.length && (last || chords[c].$1 < end)) {
      final (at, chord) = chords[c++];
      mine.add((math.min(at, end) - start, chord));
    }
    words.add((text: text.substring(start, end), chords: mine));
  }
  return words;
}

/// Linha de letra com acordes por cima: quando um acorde passa do fim de uma
/// palavra, ele avança sobre a palavra seguinte em vez de abrir buraco na
/// frase, e só empurra a próxima palavra quando há outro acorde colidindo.
class _ChordLyricLine extends StatelessWidget {
  const _ChordLyricLine({
    required this.words,
    required this.lyricsStyle,
    required this.sectionStyle,
    required this.chordStyle,
  });

  final List<_Word> words;
  final TextStyle lyricsStyle;
  final TextStyle sectionStyle;
  final TextStyle chordStyle;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    // O que o `Text` aplica sozinho (negrito e espaçamento do sistema) entra
    // na medida, senão a palavra sai cortada e o acorde fora da sílaba.
    final bold = MediaQuery.boldTextOf(context);
    final letterSpacing = MediaQuery.maybeLetterSpacingOverrideOf(context);
    final wordSpacing = MediaQuery.maybeWordSpacingOverrideOf(context);
    double width(String value, TextStyle style) {
      if (value.isEmpty) return 0;
      var effective = base.merge(style);
      if (bold) {
        effective = effective.merge(const TextStyle(fontWeight: FontWeight.bold));
      }
      effective = effective.copyWith(
        letterSpacing: letterSpacing ?? effective.letterSpacing,
        wordSpacing: wordSpacing ?? effective.wordSpacing,
      );
      final painter = TextPainter(
        text: TextSpan(text: value, style: effective),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final result = painter.width;
      painter.dispose();
      return result;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final rows = <({
          double width,
          List<({double left, String text, TextStyle style})> words,
          List<({double left, String chord})> chords,
        })>[];

        var lineWords = <({double left, String text, TextStyle style})>[];
        var lineChords = <({double left, String chord})>[];
        var x = 0.0;
        var chordRight = 0.0;
        var chordMax = 0.0;

        for (final word in words) {
          final isLabel =
              word.chords.isEmpty && isChordSectionLabel(word.text);
          final wordStyle = isLabel ? sectionStyle : lyricsStyle;
          final displayText = isLabel
              ? '${_displaySectionLabel(word.text)}'
                  '${word.text.substring(word.text.trimRight().length)}'
              : word.text;
          final wordWidth = width(displayText, wordStyle);

          final localChords = <(double, String, double)>[];
          var localChordEnd = 0.0;
          for (final (at, chord) in word.chords) {
            final atWidth = width(displayText.substring(0, at), wordStyle);
            final left = localChords.isEmpty
                ? atWidth
                : math.max(atWidth, localChordEnd);
            final cw = width(chord, chordStyle);
            localChords.add((left, chord, cw));
            // A folga impede "A4 A" no fim da linha de virar "A4A".
            localChordEnd = left + cw + AppSpacing.xs;
          }

          var textX = localChords.isEmpty
              ? x
              : math.max(x, chordRight - localChords.first.$1);
          var nextX = textX + wordWidth;
          var nextChordMax = localChords.isEmpty
              ? chordMax
              : math.max(
                  chordMax,
                  textX + localChords.last.$1 + localChords.last.$3,
                );

          if (lineWords.isNotEmpty &&
              maxWidth.isFinite &&
              math.max(nextX, nextChordMax) > maxWidth) {
            rows.add(
              (
                width: math.max(x, chordMax),
                words: lineWords,
                chords: lineChords,
              ),
            );
            lineWords = [];
            lineChords = [];
            x = 0;
            chordRight = 0;
            chordMax = 0;
            textX = 0;
            nextX = wordWidth;
            nextChordMax = localChords.isEmpty
                ? 0
                : localChords.last.$1 + localChords.last.$3;
          }

          lineWords.add((left: textX, text: displayText, style: wordStyle));
          for (final (left, chord, cw) in localChords) {
            lineChords.add((left: textX + left, chord: chord));
            chordMax = math.max(chordMax, textX + left + cw);
            chordRight = math.max(
              chordRight,
              textX + left + cw + AppSpacing.xs,
            );
          }
          x = nextX;
        }

        if (lineWords.isNotEmpty) {
          rows.add(
            (
              width: math.max(x, chordMax),
              words: lineWords,
              chords: lineChords,
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final row in rows)
              // Palavra com acordes mais larga que a tela (A+ no máximo,
              // celular estreito) encolhe até caber, em vez de sair cortada.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: row.width,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (row.chords.isNotEmpty)
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Text(' ', style: chordStyle),
                            for (final c in row.chords)
                              Positioned(
                                left: c.left,
                                top: 0,
                                child: Text(
                                  c.chord,
                                  style: chordStyle,
                                  softWrap: false,
                                ),
                              ),
                          ],
                        ),
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Text(' ', style: lyricsStyle),
                          for (final w in row.words)
                            Positioned(
                              left: w.left,
                              top: 0,
                              child: Text(
                                w.text,
                                style: w.style,
                                softWrap: false,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A letra das músicas de um culto, **uma depois da outra**.
///
/// Aberta pela folha da música da escala. O botão "Letra" dali abria o site
/// (com anúncios) mesmo com a letra guardada logo abaixo; agora abre esta
/// tela, que é a letra no app com o tom **desta escala** no topo, o tamanho
/// ajustável e o "Próxima" levando à música seguinte do culto — é o que se
/// faz no ensaio, e antes exigia voltar à escala e abrir outra folha.
class EventLyricsScreen extends ConsumerStatefulWidget {
  const EventLyricsScreen({
    super.key,
    required this.teamId,
    required this.songs,
    required this.initialIndex,
    this.chordMode = false,
    this.eventId,
  });

  /// A equipe **da escala**, para buscar a letra no repertório certo.
  final String teamId;

  /// A escala, para o tom ao vivo: na cifra, o leitor confere o tom de tempo
  /// em tempo, e quem lidera grava o tom que acertou no ensaio.
  final String? eventId;

  /// As músicas do culto, na ordem da escala.
  final List<EventSong> songs;
  final int initialIndex;
  final bool chordMode;

  @override
  ConsumerState<EventLyricsScreen> createState() => _EventLyricsScreenState();
}

class _EventLyricsScreenState extends ConsumerState<EventLyricsScreen> {
  final _listKey = GlobalKey<_AutoScrollListState>();
  int? _steps;
  Timer? _poll;
  bool _checking = false;
  bool _savingKey = false;

  /// Os tons que o servidor devolveu desde que a tela abriu, por
  /// `culto:música`. Ausente = vale o que veio com a escala.
  final _liveKeys = <String, String?>{};

  static String _slot(EventSong song) => '${song.serviceId}:${song.songId}';

  String? _keyOf(EventSong song) =>
      _liveKeys.containsKey(_slot(song)) ? _liveKeys[_slot(song)] : song.key;

  /// A versão da cifra que esta pessoa escolheu para a música aberta; nulo
  /// segue a da escala. O registro separa "escolhi a original" de "não mexi".
  ({String? id})? _version;

  /// As versões gravadas para todos desde que a tela abriu, por `culto:música`.
  final _savedVersions = <String, String?>{};

  String? _scheduleVersion(EventSong song) =>
      _savedVersions.containsKey(_slot(song))
          ? _savedVersions[_slot(song)]
          : song.chordVersionId;

  void _move(int delta) => setState(() {
        _index += delta;
        _steps = null;
        _version = null;
      });

  Future<void> _useVersionForAll(EventSong song, String? versionId) async {
    setState(() => _savingKey = true);
    try {
      await ref
          .read(eventRepositoryProvider)
          .setSongChordVersion(widget.eventId!, song, versionId);
      if (!mounted) return;
      setState(() {
        _savedVersions[_slot(song)] = versionId;
        _version = null;
      });
      ref.invalidate(eventProvider(widget.eventId!));
      showAppSnackBar(
        context,
        'Esta versão da cifra vale para todos nesta escala.',
        tone: AppTone.success,
      );
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.message, tone: AppTone.danger);
      }
    } finally {
      if (mounted) setState(() => _savingKey = false);
    }
  }

  late int _index = widget.initialIndex.clamp(0, widget.songs.length - 1);

  @override
  void initState() {
    super.initState();
    // Só na cifra: é nela que o tom muda o que se toca. Cinco segundos é o
    // atraso de um aviso falado; a rota tem limite próprio na API.
    if (widget.chordMode && widget.eventId != null) {
      _poll = Timer.periodic(const Duration(seconds: 5), (_) => _checkKeys());
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _checkKeys() async {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    // Fora da tela (outro app, aba escondida) não pergunta.
    if (_checking ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
      return;
    }
    _checking = true;
    try {
      final live =
          await ref.read(eventRepositoryProvider).liveSongs(widget.eventId!);
      if (!mounted) return;
      final atual = widget.songs[_index];
      final before = _keyOf(atual);
      setState(() {
        for (final song in widget.songs) {
          final now = live[_slot(song)];
          if (now == null) continue;
          _liveKeys[_slot(song)] = now.key;
          // A versão combinada também chega sozinha; a escolha pessoal fica.
          if (now.hasChordVersion) {
            _savedVersions[_slot(song)] = now.chordVersionId;
          }
        }
        // O tom combinado mudou: a transposição pessoal deixa de valer.
        if (_keyOf(atual) != before) _steps = null;
      });
      final now = _keyOf(atual);
      if (now != before && now != null) {
        showAppSnackBar(context, 'Tom mudou para $now.');
      }
    } catch (_) {
      // Sem rede no ensaio: o leitor segue com o tom que já tem.
    } finally {
      _checking = false;
    }
  }

  /// Grava o tom que quem lidera acertou no −/+ como o tom desta música
  /// nesta escala. Não avisa ninguém no celular: os leitores abertos mudam
  /// sozinhos, e quem abrir depois já abre no tom novo.
  Future<void> _useForAll(EventSong song, String key) async {
    setState(() => _savingKey = true);
    try {
      await ref
          .read(eventRepositoryProvider)
          .setSongKey(widget.eventId!, song, key);
      if (!mounted) return;
      setState(() {
        _liveKeys[_slot(song)] = key;
        _steps = null;
      });
      ref.invalidate(eventProvider(widget.eventId!));
      showAppSnackBar(
        context,
        'Tom $key para todos nesta escala.',
        tone: AppTone.success,
      );
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.message, tone: AppTone.danger);
      }
    } finally {
      if (mounted) setState(() => _savingKey = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeepScreenOn(
      child: ReaderThemed(child: Builder(builder: _buildScreen)),
    );
  }

  Widget _buildScreen(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final atual = widget.songs[_index];
    final atualKey = _keyOf(atual);
    final full = ref.watch(
      songProvider((teamId: widget.teamId, songId: atual.songId)),
    );
    final anterior = _index > 0 ? widget.songs[_index - 1] : null;
    final proxima =
        _index < widget.songs.length - 1 ? widget.songs[_index + 1] : null;

    // Anterior e próxima no alto, sempre à mão: a barra de baixo some
    // enquanto se lê. O nome da próxima também fica no fim da música.
    final navigation = [
      if (widget.songs.length > 1) ...[
        IconButton(
          tooltip: anterior == null ? null : 'Anterior: ${anterior.title}',
          icon: const Icon(AppIcons.caretLeft),
          onPressed: anterior == null ? null : () => _move(-1),
        ),
        IconButton(
          tooltip: proxima == null ? null : 'Próxima: ${proxima.title}',
          icon: const Icon(AppIcons.caretRight),
          onPressed: proxima == null ? null : () => _move(1),
        ),
      ],
    ];

    final title = widget.chordMode ? 'Cifra' : 'Letra';
    final song = full.valueOrNull?.data;
    final cachedAt = full.valueOrNull?.cachedAt;
    final scheduleVersion = _scheduleVersion(atual);
    final versionId = _version != null ? _version!.id : scheduleVersion;
    final version = song?.chordVersion(versionId);
    final sourceKey =
        normalizeMusicalKey(version?.chordsKey ?? song?.chordsKey);
    final stepsBase = _stepsBase(atualKey, sourceKey);
    final prefs = SongKeySteps.prefsOf(ref);
    final steps =
        _steps ?? SongKeySteps.read(prefs, atual.songId, stepsBase);
    final target = _readerTarget(atualKey, sourceKey, steps);
    final capo = ref.watch(songCapoProvider(atual.songId));
    final currentKey = sourceKey == null ? null : target ?? sourceKey;
    final displayTarget = capoTargetKey(
      target: target,
      sourceKey: sourceKey,
      capo: capo,
    );
    final canTranspose = sourceKey != null && song!.hasChords;
    // Papel da equipe DA ESCALA, não da equipe ativa (armadilha 10).
    final myTeam = ref
        .watch(authControllerProvider)
        .teams
        .where((t) => t.teamId == widget.teamId)
        .firstOrNull;
    final leadsTeam = myTeam?.canManage ?? false;
    // Quem ministra a escala publicada também grava o tom e a versão para
    // todos: o repertório dela é seu. A escala já está carregada embaixo
    // (o leitor abre da tela dela), e quem lidera nem precisa dela.
    final event = widget.eventId == null || leadsTeam
        ? null
        : ref.watch(eventProvider(widget.eventId!)).valueOrNull?.data;
    final editsSongs = event?.songsEditableBy(
          canManage: leadsTeam,
          membershipId: myTeam?.membershipId,
        ) ??
        leadsTeam;
    final canManage = widget.chordMode && widget.eventId != null && editsSongs;
    final offerKey = canManage &&
            steps != null &&
            target != null &&
            target != normalizeMusicalKey(atualKey)
        ? target
        : null;
    // Só oferece gravar o que existe: a versão apagada cai na original.
    final offerVersion = canManage &&
        _version != null &&
        version?.id != song?.chordVersion(scheduleVersion)?.id;
    // A música buscada agora vence a cópia da escala: quem lidera pode ter
    // acabado de gravar o BPM pelo repertório.
    final tempoBpm = song != null ? song.tempoBpm : atual.tempoBpm;
    final meter = song != null ? song.timeSignature : atual.timeSignature;
    final detalhes = [
      if (widget.songs.length > 1) '${_index + 1} de ${widget.songs.length}',
      if (atual.hymnal != null) atual.hymnal!.label,
      if (!widget.chordMode && (atualKey?.isNotEmpty ?? false)) 'Tom $atualKey',
      if (atual.momentText != null) atual.momentText!,
    ].join(' · ');

    return _ReaderShortcuts(
      onPageDown: () => _listKey.currentState?.pageDown(
        onEnd: proxima == null ? null : () => _move(1),
      ),
      onScrollDown: () => _listKey.currentState?.pageDown(),
      onPageUp: () => _listKey.currentState?.pageUp(),
      onNextSong: proxima == null ? null : () => _move(1),
      onPreviousSong: anterior == null ? null : () => _move(-1),
      child: Scaffold(
        appBar: AppBar(title: Text(title), actions: navigation),
        body: SafeArea(
          top: false,
          child: AppContentWidth.reading(
            child: Column(
              children: [
                if (cachedAt != null) CacheStampBanner(cachedAt: cachedAt),
                if (offerKey != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.xs,
                      AppSpacing.lg,
                      0,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      heightFactor: 1,
                      child: TextButton.icon(
                        onPressed: _savingKey
                            ? null
                            : () => _useForAll(atual, offerKey),
                        icon: const Icon(AppIcons.usersThree),
                        label: Text('Usar $offerKey para todos'),
                      ),
                    ),
                  ),
                if (offerVersion)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.xs,
                      AppSpacing.lg,
                      0,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      heightFactor: 1,
                      child: TextButton.icon(
                        onPressed: _savingKey
                            ? null
                            : () => _useVersionForAll(atual, version?.id),
                        icon: const Icon(AppIcons.usersThree),
                        label: Text(
                          version == null
                              ? 'Usar a original para todos'
                              : 'Usar "${version.name}" para todos',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: AutoScrollList(
                    key: _listKey,
                    restartKey: '$_index:${atual.songId}',
                    onSwipe: (delta) {
                      final to = _index + delta;
                      if (to >= 0 && to < widget.songs.length) _move(delta);
                    },
                    keyControl: widget.chordMode && canTranspose
                        ? _keyControl(
                            currentKey: currentKey!,
                            capo: capo,
                            onStep: (step) {
                              final next = (_steps ?? steps ?? 0) + step;
                              setState(() => _steps = next);
                              SongKeySteps.write(
                                  prefs, atual.songId, stepsBase, next,
                              );
                            },
                            onReset: steps == null
                                ? null
                                : () {
                                    setState(() => _steps = null);
                                    SongKeySteps.write(
                                        prefs, atual.songId, stepsBase, null,
                                    );
                                  },
                            onCapo: () async {
                              final songId = atual.songId;
                              final picked = await showCapoSheet(
                                context,
                                selected: capo,
                                soundingKey: currentKey,
                              );
                              if (picked != null && mounted) {
                                await ref
                                    .read(songCapoProvider(songId).notifier)
                                    .setFret(picked);
                              }
                            },
                          )
                        : null,
                    options: _ReaderMenu(
                      url: widget.chordMode
                          ? (song?.hasChords == false
                              ? null
                              : song?.chordsUrl ?? atual.chordsUrl)
                          : atual.lyricsUrl,
                      chordVersion: !widget.chordMode
                          ? null
                          : _chordVersionAction(
                              context,
                              ref,
                              song: song,
                              selectedId: version?.id,
                              // Criar versão da cifra mexe na música do
                              // repertório: continua da liderança.
                              manageTeamId:
                                  canManage && leadsTeam ? widget.teamId : null,
                              onPicked: (id, _) => setState(() {
                                _version = (id: id);
                                _steps = null;
                              }),
                            ),
                      onMetronome: tempoBpm == null
                          ? null
                          : () => showMetronomeSheet(
                                context,
                                songId: atual.songId,
                                title: atual.title,
                                bpm: tempoBpm,
                                timeSignature: meter,
                                saveTeamId: leadsTeam ? widget.teamId : null,
                              ),
                    ),
                    click: tempoBpm == null
                        ? null
                        : ClickButton(
                            key: ValueKey(_slot(atual)),
                            songId: atual.songId,
                            bpm: tempoBpm,
                            timeSignature: meter,
                          ),
                    children: [
                      ..._readerHeader(
                        context,
                        atual.title,
                        detalhes,
                        myNote: song?.myNote,
                        // A da escala vem antes: é o que se lê antes de a
                        // música começar.
                        scheduleNote: atual.myNote,
                      ),
                      if (atual.note?.isNotEmpty ?? false) ...[
                        Text(
                          atual.note!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      full.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(AppSpacing.xl),
                          child: AppLoading(),
                        ),
                        error: (_, __) => AppErrorState(
                          message:
                              'Não foi possível carregar a ${title.toLowerCase()}.',
                          onRetry: () => ref.invalidate(
                            songProvider(
                              (teamId: widget.teamId, songId: atual.songId),
                            ),
                          ),
                        ),
                        data: (cached) => widget.chordMode
                            ? ChordSheetView(
                                baseChords:
                                    version == null ? null : cached.data.chords,
                                chords: version?.chords ?? cached.data.chords,
                                sourceKey:
                                    version?.chordsKey ?? cached.data.chordsKey,
                                targetKey: displayTarget,
                                chordsUrl:
                                    cached.data.chordsUrl ?? atual.chordsUrl,
                              )
                            : cached.data.hasLyrics
                                ? LyricsText(lyrics: cached.data.lyrics!)
                                : Text(
                                    'A letra desta música ainda não foi guardada no '
                                    'Pauta.',
                                    style:
                                        theme.textTheme.bodyMedium?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                      ),
                      // Onde a música acaba é onde se procura a próxima.
                      if (proxima != null)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.lg),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => _move(1),
                              iconAlignment: IconAlignment.end,
                              icon: const Icon(AppIcons.caretRight),
                              label: Text('Próxima: ${proxima.title}'),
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
    );
  }
}

/// A letra inteira, sem nada em volta.
///
/// É a tela de quem está ensaiando com o celular na estante: título para
/// saber que é a música certa, e o texto em corpo maior. O link do site da
/// letra, quando existe, fica no topo — a letra guardada é a preferida, mas o
/// link continua sendo um recurso da música.
class SongLyricsScreen extends ConsumerStatefulWidget {
  const SongLyricsScreen({
    super.key,
    required this.song,
    this.chordMode = false,
    this.cachedAt,
    this.manageTeamId,
  });

  final Song song;
  final bool chordMode;

  /// Quando a música veio do aparelho, sem rede.
  final DateTime? cachedAt;

  /// A equipe, só para quem lidera: libera criar e editar versões da cifra
  /// e gravar o BPM pela folha do metrônomo.
  final String? manageTeamId;

  @override
  ConsumerState<SongLyricsScreen> createState() => _SongLyricsScreenState();
}

class _SongLyricsScreenState extends ConsumerState<SongLyricsScreen> {
  final _listKey = GlobalKey<_AutoScrollListState>();
  int? _steps;

  /// A música como está agora: muda quando uma versão é criada ou editada.
  late Song _song = widget.song;
  String? _versionId;

  /// O BPM que quem lidera acabou de gravar pela folha do metrônomo.
  int? _tempo;

  @override
  Widget build(BuildContext context) {
    final song = _song;
    final version = song.chordVersion(_versionId);
    final url = widget.chordMode ? song.chordsUrl : song.lyricsUrl;
    final sourceKey = normalizeMusicalKey(version?.chordsKey ?? song.chordsKey);
    final stepsBase = _stepsBase(song.defaultKey, sourceKey);
    final prefs = SongKeySteps.prefsOf(ref);
    final steps = _steps ?? SongKeySteps.read(prefs, song.id, stepsBase);
    final target = _readerTarget(song.defaultKey, sourceKey, steps);
    final capo = ref.watch(songCapoProvider(song.id));
    final currentKey = sourceKey == null ? null : target ?? sourceKey;
    final displayTarget = capoTargetKey(
      target: target,
      sourceKey: sourceKey,
      capo: capo,
    );
    final canTranspose = sourceKey != null && song.hasChords;
    final tempo = _tempo ?? song.tempoBpm;

    return KeepScreenOn(
      child: ReaderThemed(
        child: Builder(
          builder: (context) => _ReaderShortcuts(
            onPageDown: () => _listKey.currentState?.pageDown(),
            onScrollDown: () => _listKey.currentState?.pageDown(),
            onPageUp: () => _listKey.currentState?.pageUp(),
            child: Scaffold(
              appBar: AppBar(
                title: Text(widget.chordMode ? 'Cifra' : 'Letra'),
              ),
              body: SafeArea(
                top: false,
                child: AppContentWidth.reading(
                  child: Column(
                    children: [
                      if (widget.cachedAt != null)
                        CacheStampBanner(cachedAt: widget.cachedAt!),
                      Expanded(
                        child: AutoScrollList(
                          key: _listKey,
                          restartKey: song.id,
                          keyControl: widget.chordMode && canTranspose
                              ? _keyControl(
                                  currentKey: currentKey!,
                                  capo: capo,
                                  onStep: (step) {
                                    final next = (_steps ?? steps ?? 0) + step;
                                    setState(() => _steps = next);
                                    SongKeySteps.write(
                                        prefs, song.id, stepsBase, next,
                                    );
                                  },
                                  onReset: steps == null
                                      ? null
                                      : () {
                                          setState(() => _steps = null);
                                          SongKeySteps.write(
                                              prefs, song.id, stepsBase, null,
                                          );
                                        },
                                  onCapo: () async {
                                    final picked = await showCapoSheet(
                                      context,
                                      selected: capo,
                                      soundingKey: currentKey,
                                    );
                                    if (picked != null && mounted) {
                                      await ref
                                          .read(
                                            songCapoProvider(song.id).notifier,
                                          )
                                          .setFret(picked);
                                    }
                                  },
                                )
                              : null,
                          options: _ReaderMenu(
                            url: widget.chordMode && !song.hasChords
                                ? null
                                : url,
                            chordVersion: !widget.chordMode
                                ? null
                                : _chordVersionAction(
                                    context,
                                    ref,
                                    song: song,
                                    selectedId: version?.id,
                                    manageTeamId: widget.manageTeamId,
                                    onPicked: (id, updated) => setState(() {
                                      _song = updated;
                                      _versionId = id;
                                      _steps = null;
                                    }),
                                  ),
                            onMetronome: tempo == null
                                ? null
                                : () => showMetronomeSheet(
                                      context,
                                      songId: song.id,
                                      title: song.title,
                                      bpm: tempo,
                                      timeSignature: song.timeSignature,
                                      saveTeamId: widget.manageTeamId,
                                      onBpmSaved: (bpm) {
                                        if (mounted) {
                                          setState(() => _tempo = bpm);
                                        }
                                      },
                                    ),
                          ),
                          click: tempo == null
                              ? null
                              : ClickButton(
                                  songId: song.id,
                                  bpm: tempo,
                                  timeSignature: song.timeSignature,
                                ),
                          children: [
                            ..._readerHeader(
                              context,
                              song.displayTitle,
                              song.subtitle,
                              myNote: song.myNote,
                            ),
                            if (widget.chordMode)
                              ChordSheetView(
                                baseChords:
                                    version == null ? null : song.chords,
                                chords: version?.chords ?? song.chords,
                                sourceKey:
                                    version?.chordsKey ?? song.chordsKey,
                                targetKey: displayTarget,
                                chordsUrl: song.chordsUrl,
                              )
                            else
                              LyricsText(lyrics: song.lyrics ?? ''),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
