import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/kudos/data/kudo_repository.dart';
import 'package:louvor_app/features/kudos/domain/kudo.dart';
import 'package:louvor_app/features/kudos/presentation/event_kudos_section.dart';

/// A seção Elogios da escala: some sem nada a mostrar, e o "Elogiar" só
/// aparece quando sobra alguém a elogiar — o servidor pode dizer que ainda
/// restam envios quando todos os colegas já foram elogiados.
void main() {
  final ontem = DateTime.now()
      .toUtc()
      .subtract(const Duration(days: 1))
      .toIso8601String();
  final escala = Event.fromJson({
    'id': 'e1',
    'teamId': 't1',
    'title': null,
    'startsAt': ontem,
    'rehearsalAt': null,
    'location': null,
    'notes': null,
    'colorPalette': null,
    'status': 'PUBLISHED',
    'timezone': 'America/Sao_Paulo',
    'services': [
      {'id': 's1', 'label': 'Manhã', 'startsAt': ontem, 'sortOrder': 0},
    ],
    'assignments': [
      {
        'positionId': 'p1',
        'positionName': 'Baixo',
        'sortOrder': 0,
        'members': [
          {
            'id': 'a1',
            'membershipId': 'm-joao',
            'displayName': 'João',
            'note': null,
            'isRegisteredForPosition': true,
          },
          {
            'id': 'a2',
            'membershipId': 'm-ana',
            'displayName': 'Ana',
            'note': null,
            'isRegisteredForPosition': true,
          },
        ],
      },
    ],
    'songs': [],
  });
  final elogio = Kudo.fromJson({
    'id': 'k1',
    'eventId': 'e1',
    'authorMembershipId': 'm-maria',
    'authorName': 'Maria',
    'recipientMembershipId': 'm-joao',
    'recipientName': 'João',
    'text': 'Mandou bem!',
    'createdAt': ontem,
    'mine': true,
    'canDelete': true,
  });

  Future<void> pump(WidgetTester tester, EventKudos data) => tester.pumpWidget(
        ProviderScope(
          overrides: [
            eventKudosProvider('e1').overrideWith((_) async => data),
          ],
          child: MaterialApp(
            home: Scaffold(body: EventKudosSection(event: escala)),
          ),
        ),
      );

  testWidgets('sem elogio e sem quem elogiar, não desenha nada',
      (tester) async {
    await pump(
      tester,
      const EventKudos(remaining: 0, recipients: [], kudos: []),
    );
    await tester.pumpAndSettle();
    expect(find.text('Elogios'), findsNothing);
  });

  testWidgets('com quem elogiar, mostra o convite e o botão', (tester) async {
    await pump(
      tester,
      const EventKudos(remaining: 3, recipients: ['m-joao'], kudos: []),
    );
    await tester.pumpAndSettle();
    expect(find.text('Elogiar'), findsOneWidget);
    expect(
      find.text('Agradeça a quem serviu com você nesta escala.'),
      findsOneWidget,
    );
  });

  testWidgets('a folha escolhe a pessoa e a frase pronta preenche o campo',
      (tester) async {
    await pump(
      tester,
      const EventKudos(
        remaining: 3,
        recipients: ['m-joao', 'm-ana'],
        kudos: [],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elogiar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('João'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('João')),
      isSemantics(isButton: true, isSelected: true),
    );

    await tester.ensureVisible(find.text('Tocou demais'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tocou demais'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Tocou demais'), findsOneWidget);
  });

  testWidgets('todos já elogiados: o elogio fica, o botão sai', (tester) async {
    await pump(
      tester,
      EventKudos(remaining: 2, recipients: const [], kudos: [elogio]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Maria para João'), findsOneWidget);
    expect(find.text('Mandou bem!'), findsOneWidget);
    expect(find.text('Elogiar'), findsNothing);
  });
}
