import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/auth/application/auth_controller.dart';
import 'package:louvor_app/features/auth/domain/auth_models.dart';
import 'package:louvor_app/features/team/data/team_repository.dart';
import 'package:louvor_app/features/team/domain/team_models.dart';
import 'package:louvor_app/features/team/presentation/team_members_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _vocal =
    Position(id: 'p1', name: 'Vocalista', category: 'VOCAL', sortOrder: 1);
const _guitar =
    Position(id: 'p2', name: 'Guitarra', category: 'INSTRUMENT', sortOrder: 2);

const _members = [
  Member(
    id: 'm1',
    displayName: 'Zé',
    role: 'MEMBER',
    hasAccount: true,
    positions: [_vocal],
  ),
  Member(
    id: 'm2',
    displayName: 'Ana',
    role: 'MEMBER',
    hasAccount: true,
    positions: [_vocal, _guitar],
  ),
  Member(
    id: 'm3',
    displayName: 'Álvaro',
    role: 'LEADER',
    hasAccount: true,
    positions: [_guitar],
  ),
  Member(
    id: 'm4',
    displayName: 'Bia',
    role: 'MEMBER',
    hasAccount: false,
    positions: [],
  ),
];

void main() {
  for (final width in [400.0, 1100.0]) {
    group('largura $width', () {
      testWidgets('lista única em ordem alfabética, cada pessoa uma vez',
          (tester) async {
        await _pump(tester, width);

        // Ana tem duas funções e aparece uma vez só; o líder não sobe ao topo.
        expect(find.text('Ana'), findsOneWidget);
        expect(find.text('Líder'), findsOneWidget);
        final ys = [
          for (final t in ['Álvaro', 'Ana', 'Bia', 'Zé'])
            tester.getTopLeft(find.text(t)).dy,
        ];
        expect(ys, [...ys]..sort());
        expect(find.text('Sem função definida'), findsOneWidget);
      });

      testWidgets('"Mais de uma função" deixa só quem tem duas ou mais',
          (tester) async {
        await _pump(tester, width);

        await tester.tap(find.text('Mais de uma função'));
        await tester.pump();

        expect(find.text('Ana'), findsOneWidget);
        expect(find.text('Zé'), findsNothing);
        expect(find.text('Álvaro'), findsNothing);
        expect(find.text('Bia'), findsNothing);
      });

      testWidgets('busca sem acento e maiúscula', (tester) async {
        await _pump(tester, width);

        await tester.enterText(find.byType(TextField), 'ALVARO');
        await tester.pump();

        expect(find.text('Álvaro'), findsOneWidget);
        expect(find.text('Ana'), findsNothing);

        await tester.enterText(find.byType(TextField), 'xyz');
        await tester.pump();
        expect(find.text('Ninguém encontrado.'), findsOneWidget);
      });
    });
  }
}

Future<void> _pump(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authControllerProvider.overrideWith(
          (ref) => _FakeAuthController(
            ref,
            AuthState.signedIn(
              const AuthUser(
                id: '1',
                name: 'Ana',
                email: 'ana@teste.com',
                mustChangePassword: false,
              ),
              [
                const TeamSummary(
                  membershipId: 'm2',
                  teamId: 't1',
                  name: 'Ministerio de Louvor',
                  role: 'MEMBER',
                  displayName: 'Ana',
                ),
              ],
            ),
          ),
        ),
        membersProvider.overrideWith((ref, _) async => _members),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const TeamMembersScreen(teamId: 't1'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeAuthController extends AuthController {
  _FakeAuthController(super.ref, this._initial);

  final AuthState _initial;

  @override
  Future<void> bootstrap() async {
    state = _initial;
  }
}
