import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/home/presentation/home_next_card.dart';
import 'package:timezone/data/latest.dart' as tzdata;

Event _event() => Event.fromJson({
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

    final cultos = find.text('Manhã 08:30\nNoite 19:00');
    final ensaio = find.text('No dia\n10:45');
    expect(cultos, findsOneWidget);
    expect(ensaio, findsOneWidget);
    // Duas linhas, como o ensaio: nenhum horário quebrou nem foi cortado.
    expect(tester.getSize(cultos).height, tester.getSize(ensaio).height);
    expect(tester.takeException(), isNull);
  });
}
