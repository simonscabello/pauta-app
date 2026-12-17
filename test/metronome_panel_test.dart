import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/features/metronome/presentation/metronome_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('pauta/metronome');

void main() {
  late List<MethodCall> calls;
  late SharedPreferences shared;

  setUp(() {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'supported' => true,
        'play' => true,
        'outputs' => ['Alto-falante do aparelho', 'Saída de fone (P2)'],
        _ => null,
      };
    });
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );

  Future<void> pump(WidgetTester tester, Widget panel) async {
    tester.view.physicalSize = const Size(900, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    shared = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(shared)],
        child: MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: panel)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Map<Object?, Object?> lastSet() =>
      calls.lastWhere((c) => c.method == 'set').arguments as Map;

  testWidgets('o metrônomo livre muda tudo na hora e guarda no aparelho',
      (tester) async {
    await pump(tester, const MetronomePanel());
    expect(find.text('120'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Aumentar o BPM (segure para 5)'));
    await tester.pump();
    expect(lastSet()['bpm'], 121);

    // O leitor de tela também consegue mudar o tempo.
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Tempo 2:'))),
      isSemantics(isButton: true, hasTapAction: true),
    );

    // Tempo 2: normal → acento → mudo.
    await tester.tap(find.bySemanticsLabel(RegExp('^Tempo 2:')));
    await tester.pump();
    expect(lastSet()['accents'], [1, 1, 0, 0]);
    await tester.tap(find.bySemanticsLabel(RegExp('^Tempo 2:')));
    await tester.pump();
    expect(lastSet()['accents'], [1, 2, 0, 0]);

    await tester.tap(find.text('Colcheias'));
    await tester.pump();
    expect(lastSet()['subdivision'], 2);
    // Contagem, timbre e compasso abrem a lista numa folha.
    await tester.tap(find.text('Contagem'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 compassos'));
    await tester.pumpAndSettle();
    expect(lastSet()['countIn'], 2);
    await tester.tap(find.text('Timbre'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cowbell'));
    await tester.pumpAndSettle();
    expect(lastSet()['sound'], 2);

    // Outro compasso: tempos e acentos voltam ao padrão dele.
    await tester.tap(find.text('Compasso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('7/8'));
    await tester.pumpAndSettle();
    expect(lastSet()['beats'], 7);
    expect(lastSet()['accents'], [1, 0, 0, 0, 0, 0, 0]);

    final saved =
        jsonDecode(shared.getString('metronome_free')!) as Map<String, dynamic>;
    expect(saved['signature'], '7/8');
    expect(saved['bpm'], 121);
    expect(shared.getInt('metronome_sound'), 2);

    // Tocar, pausar (continua dali) e parar (volta ao primeiro tempo).
    await tester.tap(find.text('Tocar'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'play');
    await tester.tap(find.text('Pausar'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'pause');
    // O Parar só aparece quando há o que parar.
    await tester.tap(find.byTooltip('Parar'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'stop');
    expect(find.byTooltip('Parar'), findsNothing);
  });

  testWidgets('a saída de áudio escolhida fica guardada', (tester) async {
    await pump(tester, const MetronomePanel());
    await tester.tap(find.text('Saída de áudio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saída de fone (P2)'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'setOutput');
    expect(calls.last.arguments, 'Saída de fone (P2)');
    expect(shared.getString('metronome_output'), 'Saída de fone (P2)');
  });

  testWidgets('na música, o BPM muda ao vivo e só quem lidera pode gravar',
      (tester) async {
    await pump(
      tester,
      const MetronomePanel(songId: 's1', title: 'Grande é o Senhor', songBpm: 72),
    );
    expect(find.text('Compasso 4/4, da música'), findsOneWidget);
    expect(find.text('7/8'), findsNothing); // o compasso é da música
    // Bater o tempo também na música, ao vivo como o − e o +.
    expect(find.text('Bater o tempo'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Aumentar o BPM (segure para 5)'));
    await tester.pump();
    expect(lastSet()['bpm'], 73);
    expect(find.textContaining('Salvar'), findsNothing);
    // O BPM ao vivo não vai para o aparelho: é da música.
    final saved = shared.getString('metronome_song_s1');
    expect(saved == null || !saved.contains('"bpm"'), isTrue);
  });

  testWidgets('quem lidera vê o botão de gravar o BPM ajustado',
      (tester) async {
    await pump(
      tester,
      const MetronomePanel(
        songId: 's1',
        title: 'Grande é o Senhor',
        songBpm: 72,
        saveTeamId: 't1',
      ),
    );
    expect(find.textContaining('Salvar'), findsNothing);
    final tap = tester.getCenter(find.text('Bater o tempo'));
    await tester.longPress(
      find.bySemanticsLabel('Aumentar o BPM (segure para 5)'),
    );
    await tester.pump();
    expect(lastSet()['bpm'], 77);
    expect(find.text('Salvar 77 bpm na música'), findsOneWidget);
    // O "Salvar" aparecendo não tira o "Bater o tempo" de baixo do dedo: o
    // toque seguinte gravaria o BPM na música (aconteceu no tablet).
    expect(tester.getCenter(find.text('Bater o tempo')), tap);
  });
}
