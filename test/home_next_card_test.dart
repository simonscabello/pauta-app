import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/events/presentation/service_period.dart';
import 'package:louvor_app/features/home/presentation/home_next_card.dart';
import 'package:timezone/data/latest.dart' as tzdata;

Event _event({Map<String, dynamic>? minister}) => Event.fromJson({
      'id': 'e1',
      'teamId': 't1',
      'title': null,
      'startsAt': '2026-12-13T11:30:00.000Z',
      'rehearsalAt': '2026-12-13T13:45:00.000Z',
      'location': null,
      'notes': null,
      'colorPalette': null,
      'status': 'PUBLISHED',
      'timezone': 'America/Sao_Paulo',
      'assignments': const [],
      'services': [
        {'id': 'manha', 'label': 'Manhã', 'startsAt': '2026-12-13T11:30:00.000Z'},
        {'id': 'noite', 'label': 'Noite', 'startsAt': '2026-12-13T22:00:00.000Z'},
      ],
      'songs': const [],
      'minister': minister,
    });

/// As fontes de verdade, para o cartão medir como no aparelho: a dos testes
/// tem toda letra da largura de um quadrado, e nela os dois cultos não cabem
/// lado a lado em 360.
Future<void> _realFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File('assets/fonts/$file').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  await load('Nunito', [
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold'])
      'Nunito-$weight.ttf',
  ]);
  await load('PhosphorRegular', ['Phosphor-Regular.ttf']);
}

/// Quantas linhas o texto ocupou na tela.
int _lines(WidgetTester tester, Finder text) {
  final paragraph = tester.renderObject<RenderParagraph>(text);
  final length = paragraph.text.toPlainText().length;
  return paragraph
      .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: length))
      .map((box) => box.top)
      .toSet()
      .length;
}

void main() {
  setUpAll(() async {
    tzdata.initializeTimeZones();
    await initializeDateFormatting('pt_BR');
  });

  Future<void> pump(
    WidgetTester tester, {
    required double width,
    double textScale = 1,
    Map<String, dynamic>? minister,
    List<String> positions = const ['Ministra', 'Vocal', 'Teclado'],
    List<({Event event, List<String> roles})> sameDay = const [],
  }) async {
    await _realFonts();
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: MyNextScheduleCard(
                event: _event(minister: minister),
                positions: positions,
                needsAnswer: true,
                daysAway: 2,
                sameDay: sameDay,
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  }

  // O cartão tinha 404 de altura, metade da tela do celular (12/2026).
  testWidgets('o cartão é compacto, com os três selos numa linha',
      (tester) async {
    await pump(tester, width: 390);

    expect(
      tester.getSize(find.byType(MyNextScheduleCard)).height,
      lessThan(215),
    );
    final selos = [
      for (final name in ['Ministra', 'Vocal', 'Teclado'])
        tester.getRect(find.text(name)).top,
    ];
    expect(selos.toSet(), hasLength(1));
    expect(_lines(tester, find.text('Domingo, 13 de dezembro')), 1);
    expect(find.text('Ensaio no dia, 10:45'), findsOneWidget);
  });

  testWidgets('no celular estreito nenhum horário quebra', (tester) async {
    for (final (width, scale) in [(320.0, 1.15), (360.0, 1.0), (360.0, 2.0)]) {
      await pump(
        tester,
        width: width,
        textScale: scale,
        minister: {'membershipId': 'm9', 'displayName': 'Gisely'},
        sameDay: [(event: _event(), roles: const ['Vocal'])],
      );
      for (final hora in ['08:30', '19:00']) {
        expect(_lines(tester, find.text(hora)), 1, reason: '$width $scale');
      }
      // O sol e a lua dizem o que "Manhã" e "Noite" diziam (12/2026).
      expect(find.byType(ServiceTimeLabel), findsNWidgets(2));
      expect(find.textContaining('Manhã'), findsNothing);
      final ensaio = find.text('Ensaio no dia, 10:45 · Gisely ministra');
      expect(ensaio, findsOneWidget);
      if (scale == 1) expect(_lines(tester, ensaio), 1);
    }
  });

  testWidgets('com a fonte aumentada, "Confirmo" desce', (tester) async {
    await pump(tester, width: 360, textScale: 1.5);

    expect(
      tester.getRect(find.text('Confirmo')).top,
      greaterThan(tester.getRect(find.text('Ensaio no dia, 10:45')).bottom),
    );
  });

  test('a sobrancelha diz o quando e que a escala é minha', () {
    expect(
      heroEyebrow(daysAway: 3, isDraft: false),
      'EM 3 DIAS · MINHA ESCALA',
    );
    expect(heroEyebrow(daysAway: 0, isDraft: false), 'HOJE · MINHA ESCALA');
    expect(
      heroEyebrow(daysAway: 1, isDraft: true),
      'AMANHÃ · MINHA ESCALA · RASCUNHO',
    );
    // Sem a contagem, o "próxima" volta: é ele que diz qual escala é.
    expect(heroEyebrow(daysAway: 45, isDraft: false), 'MINHA PRÓXIMA ESCALA');
    expect(heroEyebrow(daysAway: null, isDraft: false), 'MINHA PRÓXIMA ESCALA');
  });
}
