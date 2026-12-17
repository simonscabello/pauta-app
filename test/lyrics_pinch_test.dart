import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/songs/presentation/lyrics_reader.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences shared;
  late ProviderContainer container;

  Future<void> pump(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    shared = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(shared)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: AutoScrollList(
              restartKey: 'x',
              children: [LyricsText(lyrics: 'Canto ao Rei${'\nverso' * 120}')],
            ),
          ),
        ),
      ),
    );
  }

  double scale() => container.read(lyricsScaleProvider);

  Offset listCenter(WidgetTester tester) =>
      tester.getCenter(find.byType(ListView));

  testWidgets('dois dedos se afastando aumentam a letra e gravam no fim',
      (tester) async {
    await pump(tester);
    final c = listCenter(tester);
    final a = await tester.startGesture(c - const Offset(0, 50), pointer: 1);
    final b = await tester.startGesture(c + const Offset(0, 50), pointer: 2);
    await tester.pump();
    await b.moveBy(const Offset(0, 25));
    await a.moveBy(const Offset(0, -25));
    await tester.pump();
    expect(scale(), closeTo(1.5, 0.001));
    // Durante a pinça não grava a cada quadro.
    expect(shared.getDouble('lyrics_scale'), isNull);
    await a.up();
    await b.up();
    await tester.pump();
    expect(shared.getDouble('lyrics_scale'), closeTo(1.5, 0.001));
    final text = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(
      text.style!.fontSize,
      closeTo(AppTheme.light.textTheme.bodyLarge!.fontSize! * 1.5, 0.01),
    );
  });

  testWidgets('aproximar os dedos diminui, até o mínimo do A−',
      (tester) async {
    await pump(tester);
    final c = listCenter(tester);
    final a = await tester.startGesture(c - const Offset(0, 100), pointer: 1);
    final b = await tester.startGesture(c + const Offset(0, 100), pointer: 2);
    await tester.pump();
    await b.moveBy(const Offset(0, -180));
    await tester.pump();
    expect(scale(), LyricsScaleController.min);
    await a.up();
    await b.up();
  });

  testWidgets('um dedo só rola a letra e não muda o tamanho', (tester) async {
    await pump(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pump();
    expect(scale(), 1.0);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    expect(position.pixels, greaterThan(0));
  });
}
