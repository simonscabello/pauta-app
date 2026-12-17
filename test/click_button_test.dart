import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/core/theme/app_colors.dart';
import 'package:louvor_app/core/theme/app_icons.dart';
import 'package:louvor_app/features/songs/presentation/click_button.dart';
import 'package:louvor_app/features/songs/presentation/reader_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('pauta/metronome');

void main() {
  late List<MethodCall> calls;

  void mockEngine({required bool supported}) {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'supported' => supported,
        'play' => true,
        'outputs' => <String>[],
        _ => null,
      };
    });
  }

  Future<void> beat(WidgetTester tester, int beat, [int count = 0]) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(MethodCall('beat', [beat, count])),
      (_) {},
    );
    await tester.pump();
  }

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );

  Future<Widget> app(Widget child, {Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues(prefs);
    final shared = await SharedPreferences.getInstance();
    return ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(shared)],
      child: MaterialApp(home: Scaffold(body: Center(child: child))),
    );
  }

  testWidgets('sem motor (Android 7, navegador sem Web Audio), não aparece',
      (tester) async {
    mockEngine(supported: false);
    await tester.pumpWidget(
      await app(const ClickButton(songId: 's1', bpm: 72)),
    );
    await tester.pumpAndSettle();
    expect(find.text('72'), findsNothing);
  });

  testWidgets('toca no andamento da música, acende no tempo e para ao sair',
      (tester) async {
    mockEngine(supported: true);
    await tester.pumpWidget(
      await app(const ClickButton(songId: 's1', bpm: 60, timeSignature: '6/8')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('60'));
    await tester.pumpAndSettle();
    final set = calls.singleWhere((c) => c.method == 'set');
    // 6/8: dois tempos de semínima pontuada, com as colcheias ligadas.
    expect(set.arguments, {
      'bpm': 60,
      'beats': 2,
      'subdivision': 3,
      'accents': [1, 0],
      'countIn': 0,
      'sound': 0,
      'mainVol': 0.8,
      'accentVol': 1.0,
    });
    expect(calls.last.method, 'play');
    expect(find.byIcon(AppIcons.stop), findsOneWidget);

    // O primeiro tempo acende em lima, como o pulso do metrônomo.
    await beat(tester, 0);
    expect(find.text('1'), findsOneWidget);
    expect(
      tester.widget<ReaderBarItem>(find.byType(ReaderBarItem)).background,
      AppColors.brandLime,
    );

    await beat(tester, 1);
    expect(find.text('2'), findsOneWidget);

    // Sair do leitor (ou trocar de música) desmonta o botão e para o click.
    await tester.pumpWidget(await app(const SizedBox()));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'stop');
  });

  testWidgets('toca com o ritmo que a pessoa guardou para a música e conta',
      (tester) async {
    mockEngine(supported: true);
    await tester.pumpWidget(
      await app(
        const ClickButton(songId: 's1', bpm: 90),
        prefs: {
          'metronome_song_s1':
              '{"subdivision":2,"countIn":1,"accents":[1,0,2,0]}',
          'metronome_sound': 2,
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('90'));
    await tester.pumpAndSettle();
    final set = calls.singleWhere((c) => c.method == 'set');
    expect(
      set.arguments,
      containsPair('accents', [1, 0, 2, 0]),
    );
    expect(set.arguments, containsPair('subdivision', 2));
    expect(set.arguments, containsPair('countIn', 1));
    expect(set.arguments, containsPair('sound', 2));

    // Na contagem de entrada o botão mostra quantos tempos faltam.
    await beat(tester, 0, 4);
    expect(find.text('4'), findsOneWidget);
  });
}
