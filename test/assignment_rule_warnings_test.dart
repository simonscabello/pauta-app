import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/core/storage/read_cache.dart';
import 'package:louvor_app/features/assignments/presentation/assignment_form_screen.dart';
import 'package:louvor_app/features/events/data/event_repository.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/team/data/team_repository.dart';
import 'package:louvor_app/features/team/domain/team_models.dart';
import 'package:louvor_app/features/team/domain/workload_report.dart';
import 'package:timezone/data/latest.dart' as tzdata;

/// A escalação à mão mostra as regras da escala que ela quebra, antes de
/// salvar, e o aviso acompanha a escolha: a conta é do servidor.
void main() {
  setUpAll(() async {
    tzdata.initializeTimeZones();
    await initializeDateFormatting('pt_BR');
  });

  Widget escalacao(_FakeTeamRepository repo) {
    final event = Event.fromJson({
      'id': 'e1',
      'teamId': 't1',
      'startsAt': '2026-08-16T12:00:00.000Z',
      'status': 'DRAFT',
      'timezone': 'America/Sao_Paulo',
      'services': [
        {'id': 'sv1', 'label': 'Culto', 'startsAt': '2026-08-16T12:00:00.000Z'},
      ],
      'assignments': [
        {
          'positionId': 'p-vocal',
          'positionName': 'Vocal',
          'sortOrder': 0,
          'members': [
            {'id': 'a1', 'membershipId': 'm-kelly', 'displayName': 'Kelly'},
            {'id': 'a2', 'membershipId': 'm-marli', 'displayName': 'Marli'},
          ],
        },
      ],
      'unavailable': [
        {'membershipId': 'm-marli', 'displayName': 'Marli'},
      ],
      'songs': [],
    });
    Member member(String id, String name) => Member.fromJson({
          'id': id,
          'displayName': name,
          'role': 'MEMBER',
          'positions': [],
        });

    return ProviderScope(
      overrides: [
        eventProvider('e1').overrideWith(
          (ref) async => CachedValue(data: event, fromCache: false),
        ),
        schedulableMembersProvider('t1').overrideWith(
          (ref) async =>
              [member('m-kelly', 'Kelly'), member('m-marli', 'Marli')],
        ),
        positionsProvider('t1').overrideWith(
          (ref) async => [
            Position.fromJson({
              'id': 'p-vocal',
              'name': 'Vocal',
              'category': 'VOCAL',
            }),
          ],
        ),
        rotationProvider('t1').overrideWith(
          (ref) async => const RotationReport(weeks: 8, members: {}),
        ),
        eventsProvider(('t1', 'upcoming')).overrideWith(
          (ref) async => const CachedValue(data: <Event>[], fromCache: false),
        ),
        teamRepositoryProvider.overrideWithValue(repo),
      ],
      // Marli avisou que não pode: a tela abre com "Tirar de todas as funções".
      child: const MaterialApp(
        home:
            AssignmentFormScreen(eventId: 'e1', replaceMembershipId: 'm-marli'),
      ),
    );
  }

  testWidgets('mostra a regra quebrada e some quando a escolha muda', (
    tester,
  ) async {
    final repo = _FakeTeamRepository();
    await tester.pumpWidget(escalacao(repo));
    await tester.pumpAndSettle();

    expect(find.text('Regra da escala'), findsOneWidget);
    expect(
      find.text('Kelly e Marli nunca ficam na mesma escala.'),
      findsOneWidget,
    );
    expect(repo.calls.single, {'m-kelly', 'm-marli'});

    await tester.tap(find.text('Tirar de todas as funções'));
    await tester.pumpAndSettle();

    expect(repo.calls.last, {'m-kelly'});
    expect(find.text('Regra da escala'), findsNothing);
  });

  testWidgets('sem resposta do servidor, a tela segue sem o aviso', (
    tester,
  ) async {
    await tester.pumpWidget(escalacao(_FakeTeamRepository(fails: true)));
    await tester.pumpAndSettle();

    expect(find.text('Regra da escala'), findsNothing);
    expect(find.text('Salvar escala'), findsOneWidget);
  });
}

/// "Kelly e Marli nunca juntas", como o servidor contaria.
class _FakeTeamRepository extends TeamRepository {
  _FakeTeamRepository({this.fails = false}) : super(Dio());

  final bool fails;
  final List<Set<String>> calls = [];

  @override
  Future<List<String>> scheduleRuleWarnings(
    String teamId,
    String eventId, {
    required Map<String, Set<String>> assigned,
  }) async {
    final ids = assigned.values.expand((ids) => ids).toSet();
    calls.add(ids);
    if (fails) throw Exception('sem rede');
    return ids.containsAll({'m-kelly', 'm-marli'})
        ? ['Kelly e Marli nunca ficam na mesma escala.']
        : const [];
  }
}
