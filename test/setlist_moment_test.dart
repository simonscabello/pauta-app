import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/features/auth/application/auth_controller.dart';
import 'package:louvor_app/features/auth/domain/auth_models.dart';
import 'package:louvor_app/features/copilots/data/copilot_repository.dart';
import 'package:louvor_app/features/copilots/domain/copilot_models.dart';
import 'package:louvor_app/features/events/data/event_repository.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/events/domain/service_moments.dart';
import 'package:louvor_app/features/events/presentation/setlist_form_screen.dart';
import 'package:louvor_app/features/songs/data/song_repository.dart';
import 'package:louvor_app/features/suggestions/data/suggestion_repository.dart';
import 'package:louvor_app/features/suggestions/domain/song_suggestion.dart';
import 'package:louvor_app/features/team/data/team_repository.dart';
import 'package:louvor_app/shared/widgets/app_badge.dart';
import 'package:louvor_app/shared/widgets/app_labeled_field.dart';
import 'package:timezone/data/latest.dart' as tzdata;

/// O momento do culto na tela de montar o repertório.
///
/// É onde a escolha acontece: a mesma folha que ajusta o tom desta escala
/// ajusta o momento, porque os dois são da linha da escala e não do cadastro
/// da música — "Estou Seguro" é oferta num domingo e abertura no outro.
void main() {
  setUpAll(() async {
    tzdata.initializeTimeZones();
    await initializeDateFormatting('pt_BR');
  });

  Widget repertorio({
    Map<String, String> ministerKeys = const {},
    String role = 'OWNER',
  }) {
    final event = Event.fromJson({
      'id': 'e1',
      'teamId': 't1',
      'startsAt': '2026-08-16T12:00:00.000Z',
      'status': 'PUBLISHED',
      'timezone': 'America/Sao_Paulo',
      'services': [
        {'id': 'sv1', 'label': 'Culto', 'startsAt': '2026-08-16T12:00:00.000Z'},
      ],
      'assignments': [],
      'songs': [
        {
          'songId': 's1',
          'serviceId': 'sv1',
          'title': 'Estou Seguro',
          'key': 'G',
          'moment': 'DIZIMOS_E_OFERTAS',
          'hymnals': [
            {
              'hymnalId': 'h-cc',
              'name': 'Cantor Cristão',
              'abbreviation': 'CC',
              'number': 314,
              'isPrimary': true,
            },
          ],
        },
        {
          'songId': 's2',
          'serviceId': 'sv1',
          'title': 'Alfa e Ômega',
          'key': 'A',
        },
      ],
    });

    return ProviderScope(
      overrides: [
        // E pergunta se a equipe tem o Copiloto de Repertório.
        aiFeaturesProvider.overrideWith((ref, teamId) async => AiFeatures.none),
        eventSuggestionsProvider('e1')
            .overrideWith((ref) => const EventSuggestions(date: '2026-08-16')),
        // A montagem pede o histórico das músicas ao abrir.
        songHistoryProvider.overrideWith((ref, teamId) async => const {}),
        // A lista da equipe: os de fábrica e um que ela cadastrou.
        serviceMomentsProvider.overrideWith(
          (ref, teamId) async => [
            for (final (i, m) in fallbackTeamMoments().indexed)
              TeamMoment(
                id: 'm-${m.systemKey}',
                name: m.name,
                systemKey: m.systemKey,
                sortOrder: i,
              ),
            const TeamMoment(id: 'm-missoes', name: 'Culto de Missões'),
          ],
        ),
        teamRepositoryProvider.overrideWithValue(_FakeTeamRepository()),
        authControllerProvider.overrideWith(
          (ref) => _FakeAuthController(ref, role),
        ),
        ministerKeysProvider.overrideWith(
          (ref, eventId) async => (ministerName: 'Ana', keys: ministerKeys),
        ),
      ],
      child: MaterialApp(
        home: SetlistFormScreen(teamId: 't1', eventId: 'e1', event: event),
      ),
    );
  }

  testWidgets('o momento é o título do trecho, e a linha fica com o hinário',
      (tester) async {
    await tester.pumpWidget(repertorio());

    expect(find.text('Dízimos e Ofertas'), findsOneWidget);
    expect(find.text('314 CC'), findsOneWidget);
  });

  testWidgets('a seta desce o momento inteiro', (tester) async {
    await tester.pumpWidget(repertorio());
    double y(String texto) => tester.getTopLeft(find.text(texto)).dy;
    expect(y('Estou Seguro'), lessThan(y('Alfa e Ômega')));

    await tester.tap(find.byTooltip('Descer Dízimos e Ofertas'));
    await tester.pumpAndSettle();

    expect(y('Alfa e Ômega'), lessThan(y('Dízimos e Ofertas')));
    expect(y('Dízimos e Ofertas'), lessThan(y('Estou Seguro')));
  });

  testWidgets('a música sem hinário e sem momento não ganha placeholder', (
    tester,
  ) async {
    await tester.pumpWidget(repertorio());

    // A linha de apoio dela é só o tom, sem "—". "Sem momento" é o título do
    // trecho, uma vez, porque outra música do culto tem momento.
    expect(find.widgetWithText(AppBadge, 'A'), findsOneWidget);
    expect(find.text('Sem momento'), findsOneWidget);
  });

  testWidgets('a folha da linha oferece os momentos, e nenhum vem marcado', (
    tester,
  ) async {
    await tester.pumpWidget(repertorio());

    await tester.tap(find.text('Alfa e Ômega'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('Momento do culto (opcional)'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Abertura'), findsOneWidget);
    expect(
      find.widgetWithText(ChoiceChip, 'Dízimos e Ofertas'),
      findsOneWidget,
    );

    // Nenhum marcado: "Momento de Louvor" seria o palpite fácil, e poria na
    // escala uma decisão que ninguém tomou.
    final marcados = tester
        .widgetList<ChoiceChip>(find.byType(ChoiceChip))
        .where((chip) => chip.selected);
    expect(marcados, isEmpty);
  });

  testWidgets('o tom de costume de quem ministra vira um toque', (
    tester,
  ) async {
    // A Ana ministra, e cantou "Alfa e Ômega" em D da última vez.
    await tester.pumpWidget(repertorio(ministerKeys: {'s2': 'D'}));

    await tester.tap(find.text('Alfa e Ômega'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Ana cantou em D da última vez'), findsOneWidget);

    await tester.tap(find.text('Usar D'));
    await tester.pumpAndSettle();
    // Escolhido, a dica sai: ela já disse o que tinha a dizer.
    expect(find.text('Usar D'), findsNothing);
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBadge, 'D'), findsOneWidget);
  });

  testWidgets('escolher o momento passa a mostrá-lo na linha', (tester) async {
    await tester.pumpWidget(repertorio());

    await tester.tap(find.text('Alfa e Ômega'), warnIfMissed: false);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Abertura'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Abertura'), findsOneWidget);
  });

  testWidgets('"Outro" pede o nome do momento', (tester) async {
    await tester.pumpWidget(repertorio());

    await tester.tap(find.text('Alfa e Ômega'), warnIfMissed: false);
    await tester.pumpAndSettle();

    // O campo só existe depois da escolha: oferecê-lo sempre seria um campo
    // vazio a mais em toda música, para uma pergunta que quase nunca tem
    // resposta.
    expect(find.text('Qual momento'), findsNothing);

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Outro'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Outro'));
    await tester.pumpAndSettle();
    expect(find.text('Qual momento'), findsOneWidget);

    await tester.enterText(
      _campo('Qual momento'),
      'Santa Ceia',
    );
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    // O que a pessoa escreveu, e não "Outro", que não diria nada.
    expect(find.textContaining('Santa Ceia'), findsOneWidget);
  });

  testWidgets('o momento se tira do mesmo jeito que se põe', (tester) async {
    await tester.pumpWidget(repertorio());

    await tester.tap(find.text('Estou Seguro'), warnIfMissed: false);
    await tester.pumpAndSettle();

    // Tocar no que já está marcado limpa: é como se volta atrás sem um chip
    // "nenhum" ocupando a primeira posição.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Dízimos e Ofertas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Dízimos e Ofertas'), findsNothing);
    // O hinário fica: ele é do cadastro da música, não desta escala.
    expect(find.textContaining('314 CC'), findsOneWidget);
  });

  testWidgets('o momento que a equipe cadastrou aparece entre os chips', (
    tester,
  ) async {
    await tester.pumpWidget(repertorio());

    await tester.tap(find.text('Alfa e Ômega'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Culto de Missões'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Culto de Missões'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Culto de Missões'), findsOneWidget);
  });

  testWidgets(
      'quem só ministra não cria momento: a lista da equipe é da liderança',
      (tester) async {
    await tester.pumpWidget(repertorio(role: 'MEMBER'));

    await tester.tap(find.text('Alfa e Ômega'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ChoiceChip, 'Culto de Missões'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Novo momento'), findsNothing);
  });

  testWidgets('"Novo momento" cadastra ali mesmo e já marca', (tester) async {
    await tester.pumpWidget(repertorio());

    await tester.tap(find.text('Alfa e Ômega'), warnIfMissed: false);
    await tester.pumpAndSettle();
    // Com o momento cadastrado na lista, a folha cresce: o chip fica abaixo
    // da dobra da tela de teste.
    await tester.ensureVisible(find.widgetWithText(ActionChip, 'Novo momento'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'Novo momento'));
    await tester.pumpAndSettle();

    await tester.enterText(
      _campo('Nome do novo momento'),
      'Apelo',
    );
    // O da folha, por cima do "Adicionar" de cada culto na tela.
    await tester.ensureVisible(find.text('Adicionar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adicionar').last);
    await tester.pumpAndSettle();

    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Apelo'),
    );
    expect(chip.selected, isTrue);

    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Apelo'), findsOneWidget);
  });
}

/// A conta da equipe t1, no papel pedido.
class _FakeAuthController extends AuthController {
  _FakeAuthController(super.ref, this._role);

  final String _role;

  @override
  Future<void> bootstrap() async {
    state = AuthState.signedIn(
      const AuthUser(
        id: 'u1',
        name: 'Josy',
        email: 'josy@teste.com',
        mustChangePassword: false,
      ),
      [
        TeamSummary(
          membershipId: 'm1',
          teamId: 't1',
          name: 'Ministério',
          role: _role,
          displayName: 'Josy',
        ),
      ],
    );
  }
}

/// Cadastra o momento sem servidor, como o servidor responderia.
class _FakeTeamRepository extends TeamRepository {
  _FakeTeamRepository() : super(Dio());

  @override
  Future<TeamMoment> addServiceMoment(String teamId, String name) async =>
      TeamMoment(id: 'm-novo', name: name, sortOrder: 7);
}

/// O campo pelo rótulo, que fica em cima dele ([AppLabeledField]).
Finder _campo(String label, [Type type = TextField]) => find.descendant(
      of: find.widgetWithText(AppLabeledField, label),
      matching: find.byType(type),
    );
