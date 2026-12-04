import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/auth/presentation/splash_frame.dart';
import 'package:louvor_app/features/auth/presentation/splash_screen.dart';
import 'package:louvor_app/shared/widgets/app_brand_mark.dart';

void main() {
  setUp(resetSplashOpening);

  Future<void> pumpAt(
    WidgetTester tester,
    Size size, {
    bool disableAnimations = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: disableAnimations),
          child: child!,
        ),
        home: const SplashScreen(),
      ),
    );
  }

  testWidgets('a nota começa onde a abertura do sistema a deixou',
      (tester) async {
    await pumpAt(tester, const Size(412, 915));

    // A caixa de 288dp com o desenho a 0,29 do lado, o centro do desenho no
    // centro da tela (tools/generate_brand_assets.py).
    final glyph = tester.getRect(find.byType(AppBrandGlyph));
    expect(glyph.width, closeTo(288 * 0.29 * 100 / 43.5, 0.5));
    expect(glyph.left + glyph.width * 0.5, closeTo(412 / 2, 0.5));
    expect(glyph.top + glyph.height * 0.506, closeTo(915 / 2, 0.5));
  });

  testWidgets('a nota pousa no nome', (tester) async {
    await pumpAt(tester, const Size(412, 915));
    await tester.pump(const Duration(seconds: 1));

    final glyph = tester.getRect(find.byType(AppBrandGlyph));
    final name = tester.getRect(find.byType(AppWordmark));
    expect(glyph.width, closeTo(SplashFrame.wordmarkSize * 1.3208, 0.5));
    expect(name.contains(glyph.center), isTrue);
  });

  group('no Android (holdSplashOpening)', () {
    const channel = MethodChannel('pauta/abertura');
    const startWidth = 288 * 0.29 * 100 / 43.5;

    void answerWith(WidgetTester tester, Future<void> Function() reply) {
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) => reply());
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),);
    }

    testWidgets('a nota espera a abertura do sistema sair e só então voa',
        (tester) async {
      final systemSplashGone = Completer<void>();
      answerWith(tester, () => systemSplashGone.future);
      holdSplashOpening();
      await pumpAt(tester, const Size(412, 915));

      await tester.pump(const Duration(milliseconds: 600));
      expect(
        tester.getRect(find.byType(AppBrandGlyph)).width,
        closeTo(startWidth, 0.5),
      );
      expect(splashOpeningLanded.value, isFalse);

      systemSplashGone.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
        tester.getRect(find.byType(AppBrandGlyph)).width,
        closeTo(SplashFrame.wordmarkSize * 1.3208, 0.5),
      );
      expect(splashOpeningLanded.value, isTrue);
    });

    testWidgets('sem resposta do sistema, voa depois de 1 s', (tester) async {
      answerWith(tester, () => Completer<void>().future);
      holdSplashOpening();
      await pumpAt(tester, const Size(412, 915));

      await tester.pump(const Duration(milliseconds: 900));
      expect(
        tester.getRect(find.byType(AppBrandGlyph)).width,
        closeTo(startWidth, 0.5),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(seconds: 1));
      expect(splashOpeningLanded.value, isTrue);
    });
  });

  testWidgets('sem animações, o nome já aparece pronto', (tester) async {
    await pumpAt(tester, const Size(412, 915), disableAnimations: true);
    final first = tester.getRect(find.byType(AppBrandGlyph));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getRect(find.byType(AppBrandGlyph)), first);
  });

  for (final size in const [Size(1400, 900), Size(360, 800)]) {
    testWidgets('centraliza o nome em ${size.width.toInt()}px',
        (tester) async {
      await pumpAt(tester, size);
      await tester.pump(const Duration(seconds: 1));

      final screen = tester.getSize(find.byType(Scaffold));
      final name = tester.getRect(find.byType(AppWordmark));
      final spinner = tester.getRect(find.byType(CircularProgressIndicator));

      expect(name.center.dx, closeTo(screen.width / 2, 1));
      expect(spinner.center.dx, closeTo(screen.width / 2, 1));
      expect(
        (name.center.dy + spinner.center.dy) / 2,
        closeTo(screen.height / 2, 48),
      );
    });
  }
}
