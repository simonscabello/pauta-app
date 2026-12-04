import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_brand_mark.dart';

/// Quanto da abertura já passou, de 0 a 1, **para o app inteiro**.
///
/// A abertura vira desbloqueio no meio da animação quando a sessão resolve
/// como bloqueada: são duas rotas, dois `SplashFrame`. Guardado aqui, o
/// segundo continua do ponto em que o primeiro parou, em vez de recomeçar ou
/// saltar para o fim. Depois de 1, toda abertura é parada.
///
/// **Na Web começa em 1**, e não é decisão de leiaute (o `kIsWeb` que as telas
/// não têm): o boot de `web/index.html` já fez a animação inteira antes de o
/// Flutter existir, e o primeiro quadro só pode mostrar o nome no lugar.
double _openingProgress = kIsWeb ? 1 : 0;

/// Se a abertura pousou. O roteador espera por ela para sair de `/`
/// ([holdSplashOpening]); fora do app no Android ela já nasce pousada.
final ValueNotifier<bool> splashOpeningLanded = ValueNotifier(true);

bool _waitsForSystemSplash = false;
const _systemSplash = MethodChannel('pauta/abertura');

/// Liga, no Android, as duas esperas da abertura. Chamado pelo `main`, e por
/// isso fora dos testes e da Web:
///
/// - a nota só começa a voar quando a abertura do sistema saiu da frente
///   (`MainActivity`). Antes ela voava escondida, e aparecia no meio da volta;
/// - o app só sai da abertura depois de a nota pousar (o redirect de `/`).
///   Sem isso, sem sessão, o login entrava logo e ninguém via a animação. São
///   0,9 s, uma vez por processo.
void holdSplashOpening() {
  _waitsForSystemSplash = true;
  splashOpeningLanded.value = false;
}

@visibleForTesting
void resetSplashOpening([double value = 0]) {
  _openingProgress = value;
  _waitsForSystemSplash = false;
  splashOpeningLanded.value = true;
}

/// O fundo cobalto com o logotipo, usado pela [SplashScreen] e pela
/// [UnlockScreen].
///
/// **Existe para a marca não pular.** As duas telas repetiam o mesmo layout
/// em dois arquivos, e eles já tinham divergido: qualquer ajuste numa delas
/// movia a marca na hora em que a abertura vira desbloqueio. Agora só o que
/// vai embaixo ([below]) muda — o indicador, ou as saídas do desbloqueio.
///
/// **No Android a nota continua a abertura do sistema.** O sistema mostra a
/// nota lima parada no centro (`splash_symbol`); o primeiro quadro do Flutter
/// a desenha no mesmo lugar e no mesmo tamanho, a `MainActivity` tira a tela do
/// sistema, e em 0,7 s a nota dá uma volta e pousa no nome, que se revela atrás
/// dela. Na primeira abertura o app espera ela pousar antes de seguir
/// ([holdSplashOpening]); na Web o boot do `index.html` já fez a animação, e a
/// tela seguinte entra quando estiver pronta. Com "remover animações" ligado, o
/// nome já aparece pronto.
///
/// A rolagem mora aqui: as saídas com uma mensagem de erro numa tela baixa
/// passam da altura, e o frame rola em vez de estourar. Com conteúdo que
/// cabe, o bloco fica no centro da viewport.
class SplashFrame extends StatefulWidget {
  const SplashFrame({
    super.key,
    required this.below,
    this.subtitle = defaultSubtitle,
  });

  static const defaultSubtitle = 'Sua equipe no mesmo ritmo.';

  /// O corpo do nome na abertura. O boot da Web desenha no mesmo corpo.
  static const double wordmarkSize = 56;

  final Widget below;
  final String subtitle;

  @override
  State<SplashFrame> createState() => _SplashFrameState();
}

class _SplashFrameState extends State<SplashFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _opening = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: _openingProgress,
  )..addListener(() {
      _openingProgress = _opening.value;
      if (_opening.value >= 1) splashOpeningLanded.value = true;
    });

  bool _starting = false;

  // A nota voa nos primeiros 700 ms; o nome se revela da metade ao fim do voo;
  // o subtítulo e o indicador entram quando ela pousa.
  static const _flight = Interval(0, 0.78, curve: Cubic(.45, 0, .3, 1));
  static const _reveal = Interval(0.5, 0.95, curve: Cubic(.3, 0, .2, 1));
  static const _settle = Interval(0.8, 1, curve: Curves.easeOut);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _opening.value = 1;
    } else if (_opening.value < 1 && !_opening.isAnimating && !_starting) {
      _start();
    }
  }

  Future<void> _start() async {
    _starting = true;
    if (_waitsForSystemSplash && _opening.value == 0) {
      try {
        await _systemSplash
            .invokeMethod<void>('aguardarAberturaDoSistema')
            .timeout(const Duration(seconds: 1));
      } catch (_) {
        // Aberto sem a tela do sistema (ela não sai porque não veio) ou sem o
        // canal: a nota voa assim mesmo, e o app não fica preso na abertura.
      }
    }
    if (mounted && !MediaQuery.disableAnimationsOf(context)) _opening.forward();
  }

  @override
  void dispose() {
    _opening.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return Scaffold(
      // A mesma cor da abertura nativa do Android e do boot da Web: o primeiro
      // frame do Flutter substitui o splash do sistema sem um clarão ou uma
      // troca de marca.
      backgroundColor: AppColors.brandCobalt,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenPadding,
                    vertical: AppSpacing.xxl,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: AnimatedBuilder(
                      animation: _opening,
                      builder: (context, _) {
                        final t = _opening.value;
                        final settled = _settle.transform(t);
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: AppWordmark(
                                fontSize: SplashFrame.wordmarkSize,
                                glyphColor: AppColors.brandLime,
                                textColor: Colors.white,
                                decorateGlyph: t >= 1
                                    ? null
                                    : (glyph) => _FlyFromCenter(
                                          t: _flight.transform(t),
                                          screen: screen,
                                          child: glyph,
                                        ),
                                decorateText: t >= 1
                                    ? null
                                    : (text) => ClipRect(
                                          clipper: _RevealClipper(
                                            _reveal.transform(t),
                                          ),
                                          child: text,
                                        ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Opacity(
                              opacity: settled,
                              child: Text(
                                widget.subtitle,
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(color: AppColors.brandSoft),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xxl),
                            Opacity(opacity: settled, child: widget.below),
                          ],
                        );
                      },
                    ),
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

/// Desenha a nota a caminho do seu lugar no nome, saindo do centro da tela.
///
/// O leiaute não muda: a nota ocupa o lugar dela no nome desde o primeiro
/// quadro, e só a pintura é deslocada. Por isso a posição de partida é medida
/// na hora de pintar (`localToGlobal`), quando o lugar final já é conhecido.
class _FlyFromCenter extends SingleChildRenderObjectWidget {
  const _FlyFromCenter({
    required this.t,
    required this.screen,
    required super.child,
  });

  final double t;
  final Size screen;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlyFromCenter(t, screen);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFlyFromCenter renderObject,
  ) {
    renderObject
      ..t = t
      ..screen = screen;
  }
}

class _RenderFlyFromCenter extends RenderProxyBox {
  _RenderFlyFromCenter(this._t, this._screen);

  /// O lado do quadrado da nota na abertura do sistema, em dp: a caixa de
  /// 288dp com o desenho a 0,29 do lado (`RAIO_SPLASH`), e o desenho a 43,5 das
  /// 100 unidades do quadrado (`GLYPH_R`), ambos de
  /// tools/generate_brand_assets.py.
  static const double _systemBox = 288 * 0.29 * 100 / 43.5;

  /// O centro do desenho dentro do quadrado (`GLYPH_CX`, `GLYPH_CY`): o ponto
  /// que o sistema põe no centro da tela.
  static const Offset _anchor = Offset(0.5, 0.506);

  /// Quanto a nota sobe no meio do caminho, em dp.
  static const double _hop = 24;

  double _t;
  set t(double value) {
    if (value == _t) return;
    _t = value;
    markNeedsPaint();
  }

  Size _screen;
  set screen(Size value) {
    if (value == _screen) return;
    _screen = value;
    markNeedsPaint();
  }

  /// O deslocamento da pintura, ou `null` quando a nota já pousou.
  ///
  /// Vale também para `applyPaintTransform`: quem pergunta onde a nota está
  /// (o teste, a acessibilidade) recebe onde ela é desenhada.
  Matrix4? _flight() {
    if (_t >= 1) return null;
    final anchor = Offset(size.width * _anchor.dx, size.height * _anchor.dy);
    final rest = localToGlobal(anchor);
    final start = _screen.center(Offset.zero);
    final at = Offset.lerp(start, rest, _t)! -
        Offset(0, _hop * math.sin(math.pi * _t));
    final scale = _systemBox / size.width + (1 - _systemBox / size.width) * _t;
    final delta = at - rest;
    return Matrix4.identity()
      ..translateByDouble(anchor.dx + delta.dx, anchor.dy + delta.dy, 0, 1)
      ..rotateZ(-2 * math.pi * _t)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-anchor.dx, -anchor.dy, 0, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final flight = _flight();
    if (flight != null) transform.multiply(flight);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final flight = child == null ? null : _flight();
    if (flight == null) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      flight,
      super.paint,
      oldLayer: layer is TransformLayer ? layer as TransformLayer : null,
    );
  }
}

/// Revela o texto da esquerda para a direita, como a cortina do design.
class _RevealClipper extends CustomClipper<Rect> {
  const _RevealClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) =>
      // A altura sobra para cima e para baixo: o recorte é só na largura.
      Rect.fromLTRB(
        -size.width,
        -size.height,
        size.width * fraction,
        size.height * 2,
      );

  @override
  bool shouldReclip(_RevealClipper oldClipper) =>
      oldClipper.fraction != fraction;
}

/// O indicador da abertura, o mesmo nas duas telas.
class SplashProgress extends StatelessWidget {
  const SplashProgress({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox(
        width: 28,
        height: 28,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: Colors.white,
          backgroundColor: Color(0x4DFFFFFF),
        ),
      ),
    );
  }
}
