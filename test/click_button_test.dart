import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/metronome/metronome.dart';
import 'package:louvor_app/features/songs/presentation/click_button.dart';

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
        _ => null,
      };
    });
  }

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );

  Widget app(Widget child) => ProviderScope(
        child: MaterialApp(home: Scaffold(body: Center(child: child))),
      );

  test('6/8 e 12/8 contam a semínima pontuada', () {
    expect(meter('6/8'), (2, 3));
    expect(meter('12/8'), (4, 3));
    expect(meter('3/4'), (3, 1));
    expect(meter(null), (4, 1));
  });

  testWidgets('sem motor (Web, Android 7), o botão não aparece',
      (tester) async {
    mockEngine(supported: false);
    await tester.pumpWidget(app(const ClickButton(bpm: 72)));
    await tester.pumpAndSettle();
    expect(find.text('72'), findsNothing);
  });

  testWidgets('toca no andamento da música, acende no tempo e para ao sair',
      (tester) async {
    mockEngine(supported: true);
    await tester.pumpWidget(
      app(const ClickButton(bpm: 60, timeSignature: '6/8')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('60'));
    await tester.pumpAndSettle();
    final set = calls.singleWhere((c) => c.method == 'set');
    expect(set.arguments, {'bpm': 60, 'beats': 2, 'subdivision': 3});
    expect(calls.last.method, 'play');
    expect(find.byIcon(Icons.stop_rounded), findsOneWidget);

    // O motor avisa o primeiro tempo: o botão acende na cor forte.
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(const MethodCall('beat', [0, 0])),
      (_) {},
    );
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    final button = tester.widget<TextButton>(find.byType(TextButton));
    final context = tester.element(find.byType(TextButton));
    expect(
      button.style?.backgroundColor?.resolve({}),
      Theme.of(context).colorScheme.primary,
    );

    // O segundo tempo muda o número e apaga a cor forte.
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(const MethodCall('beat', [1, 0])),
      (_) {},
    );
    await tester.pump();
    expect(find.text('2'), findsOneWidget);

    // Sair do leitor (ou trocar de música) desmonta o botão e para o click.
    await tester.pumpWidget(app(const SizedBox()));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'stop');
  });
}
