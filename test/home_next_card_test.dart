import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/core/theme/app_icons.dart';
import 'package:louvor_app/core/theme/app_spacing.dart';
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

/// As fontes de verdade, para a tabela medir como no aparelho: a dos testes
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

  // Em três colunas iguais, "Noite 19:00" não cabia num terço do celular
  // estreito: quebrava e era cortado com reticências (visto em 12/2026).
  testWidgets('os horários dos cultos saem inteiros num celular estreito',
      (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.15)),
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: MyNextScheduleCard(
                event: _event(),
                positions: const ['Vocal', 'Violão'],
              ),
            ),
          ),
        ),
      ),
    );

    final noite = find.text('19:00');
    expect(find.text('08:30'), findsOneWidget);
    expect(noite, findsOneWidget);
    // Não cabendo numa linha, a tabela traz o ensaio numa linha só.
    expect(find.text('No dia · 10:45'), findsOneWidget);
    // O sol e a lua dizem o que "Manhã" e "Noite" diziam (12/2026).
    expect(find.byIcon(AppIcons.sun), findsOneWidget);
    expect(find.byIcon(AppIcons.moon), findsOneWidget);
    expect(find.textContaining('Manhã'), findsNothing);
    // Nenhum horário quebrou nem foi cortado.
    expect(_lines(tester, find.text('08:30')), 1);
    expect(_lines(tester, noite), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('os fatos vão de ponta a ponta do cartão', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: MyNextScheduleCard(
              event: _event(),
              positions: const ['Vocal'],
            ),
          ),
        ),
      ),
    );

    final cartao = tester.getRect(find.byType(MyNextScheduleCard));
    // O primeiro na margem esquerda, o último na direita (12/2026).
    expect(
      tester.getRect(find.text('CULTOS')).left,
      closeTo(cartao.left + AppSpacing.xl, 0.5),
    );
    // E o último alinha rótulo e valor por essa margem.
    for (final texto in ['ENSAIO', 'No dia\n10:45']) {
      expect(
        tester.getRect(find.text(texto)).right,
        closeTo(cartao.right - AppSpacing.xl, 0.5),
      );
    }
    expect(tester.takeException(), isNull);
  });

  // No celular de 360 (S23) os três não cabiam numa linha: o ensaio ia para a
  // direita, partido em duas linhas, e o ministrante descia sozinho para a
  // esquerda. Agora viram uma tabela, com o valor ao lado do rótulo (12/2026).
  testWidgets('no celular estreito os fatos viram uma tabela', (tester) async {
    await _realFonts();
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: MyNextScheduleCard(
              event: _event(
                minister: {'membershipId': 'm9', 'displayName': 'Gisely'},
              ),
              positions: const ['Vocal'],
            ),
          ),
        ),
      ),
    );

    final cartao = tester.getRect(find.byType(MyNextScheduleCard));
    final cultos = tester.getRect(find.text('CULTOS'));
    final ensaio = tester.getRect(find.text('ENSAIO'));
    final ministrante = tester.getRect(find.text('MINISTRANTE'));
    // Os rótulos numa coluna, na margem esquerda, um embaixo do outro.
    for (final rotulo in [cultos, ensaio, ministrante]) {
      expect(rotulo.left, closeTo(cartao.left + AppSpacing.xl, 0.5));
    }
    expect(ensaio.top, greaterThan(cultos.bottom));
    expect(ministrante.top, greaterThan(ensaio.bottom));

    // Os valores encostados na margem direita, cada um na altura do rótulo.
    final direita = cartao.right - AppSpacing.xl;
    final ensaioValor = tester.getRect(find.text('No dia · 10:45'));
    final nome = tester.getRect(find.text('Gisely'));
    expect(ensaioValor.right, closeTo(direita, 0.5));
    expect(nome.right, closeTo(direita, 0.5));
    expect(nome.top, lessThan(ministrante.bottom));
    expect(nome.bottom, greaterThan(ministrante.top));
    expect(ensaioValor.top, lessThan(ensaio.bottom));
    // Os cultos lado a lado, separados por um ponto, o último na margem.
    final manha = tester.getRect(find.byType(ServiceTimeLabel).first);
    final noite = tester.getRect(find.byType(ServiceTimeLabel).last);
    expect(find.text('·'), findsOneWidget);
    expect(noite.top, manha.top);
    expect(noite.left, greaterThan(manha.right));
    expect(noite.right, closeTo(direita, 0.5));
    expect(manha.top, lessThan(cultos.bottom));
    expect(tester.takeException(), isNull);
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
