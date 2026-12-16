import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/core/theme/app_icons.dart';
import 'package:louvor_app/core/theme/app_spacing.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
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
    final ensaio = find.text('No dia\n10:45');
    expect(find.text('08:30'), findsOneWidget);
    expect(noite, findsOneWidget);
    expect(ensaio, findsOneWidget);
    // O sol e a lua dizem o que "Manhã" e "Noite" diziam (12/2026).
    expect(find.byIcon(AppIcons.sun), findsOneWidget);
    expect(find.byIcon(AppIcons.moon), findsOneWidget);
    expect(find.textContaining('Manhã'), findsNothing);
    // Uma linha cada, metade do ensaio: nenhum horário quebrou nem foi cortado.
    expect(tester.getSize(noite).height * 2, tester.getSize(ensaio).height);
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

  // No celular de 360 (S23) o ministrante desce sozinho: fica à esquerda,
  // com o nome embaixo do rótulo, e o ensaio, que passa a ser o último da
  // linha de cima, alinha pela margem direita (12/2026).
  testWidgets('o que desce fica à esquerda, e o último da linha à direita',
      (tester) async {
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
    final rotulo = tester.getRect(find.text('MINISTRANTE'));
    final nome = tester.getRect(find.text('Gisely'));
    expect(rotulo.top, greaterThan(tester.getRect(find.text('CULTOS')).bottom));
    expect(rotulo.left, closeTo(cartao.left + AppSpacing.xl, 0.5));
    expect(nome.left, rotulo.left);
    for (final texto in ['ENSAIO', 'No dia\n10:45']) {
      expect(
        tester.getRect(find.text(texto)).right,
        closeTo(cartao.right - AppSpacing.xl, 0.5),
      );
    }
    expect(tester.takeException(), isNull);
  });
}
