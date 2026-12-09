import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/storage/read_cache.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/features/events/data/event_repository.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/home/presentation/team_setup_card.dart';
import 'package:louvor_app/features/team/data/team_repository.dart';
import 'package:louvor_app/features/team/domain/service_template.dart';
import 'package:louvor_app/features/team/domain/team_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "Primeiros passos" lê a equipe inteira: a equipe veterana sem nada à
/// frente não volta a ver "Montar a primeira escala".
void main() {
  Future<void> pump(WidgetTester tester, {required List<Event> past}) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    Member member(String id) => Member.fromJson({
          'id': id,
          'displayName': id,
          'role': 'MEMBER',
          'hasAccount': true,
          'positions': [],
        });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          serviceTemplatesProvider('t1').overrideWith(
            (ref) async => [
              ServiceTemplate.fromJson({
                'id': 's1',
                'label': 'Culto',
                'weekday': 0,
                'startMinutes': 540,
              }),
            ],
          ),
          membersProvider('t1').overrideWith(
            (ref) async => [member('a'), member('b')],
          ),
          eventsProvider(('t1', 'past')).overrideWith(
            (ref) async => CachedValue(data: past, fromCache: false),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: TeamSetupCard(teamId: 't1', hasSchedules: false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('equipe que já teve escala: nada de primeiros passos',
      (tester) async {
    final antiga = Event.fromJson({
      'id': 'e1',
      'teamId': 't1',
      'startsAt': '2026-11-15T12:00:00.000Z',
      'status': 'PUBLISHED',
      'timezone': 'America/Sao_Paulo',
      'services': [],
      'assignments': [],
      'songs': [],
    });
    await pump(tester, past: [antiga]);

    expect(find.textContaining('Primeiros passos'), findsNothing);
  });

  testWidgets('equipe sem escala nenhuma: falta montar a primeira',
      (tester) async {
    await pump(tester, past: const []);

    expect(find.text('Primeiros passos · 3 de 4'), findsOneWidget);
    expect(find.text('Montar a primeira escala'), findsOneWidget);
  });
}
