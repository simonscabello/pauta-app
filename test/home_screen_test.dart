import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/core/storage/read_cache.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/auth/application/auth_controller.dart';
import 'package:louvor_app/features/auth/domain/auth_models.dart';
import 'package:louvor_app/features/event_reviews/data/event_review_repository.dart';
import 'package:louvor_app/features/event_reviews/domain/event_review.dart';
import 'package:louvor_app/features/events/data/event_repository.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/home/domain/availability_shortcut.dart';
import 'package:louvor_app/features/home/domain/learning_songs.dart';
import 'package:louvor_app/features/home/presentation/home_screen.dart';
import 'package:louvor_app/features/onboarding/data/onboarding_repository.dart';
import 'package:louvor_app/features/songs/data/song_repository.dart';
import 'package:louvor_app/features/suggestions/data/suggestion_repository.dart';
import 'package:louvor_app/features/unavailability/data/unavailability_repository.dart';
import 'package:louvor_app/shared/widgets/app_hero_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;

/// A Home é a porta de entrada, e o que ela promete é uma resposta pessoal:
/// **a sua** próxima escala, não a da equipe. Estes testes travam essa promessa
/// e os estados em que ela não pode parecer defeito.
void main() {
  setUpAll(() async {
    tzdata.initializeTimeZones();
    await initializeDateFormatting('pt_BR');
  });

  testWidgets('a manchete é a minha escala, não a próxima da equipe',
      (tester) async {
    await _pumpHome(
      tester,
      events: [
        // A próxima da equipe é esta, e eu não estou nela.
        _event(id: 'e1', startsAt: '2026-09-13T12:00:00.000Z'),
        _event(
          id: 'e2',
          startsAt: '2026-09-20T12:00:00.000Z',
          assignments: [
            ..._group('Vocal', ['Simon']),
            ..._group('Violão', ['Simon']),
          ],
          services: [
            _service(id: 's1', startsAt: '2026-09-20T12:00:00.000Z', songs: 5),
          ],
          rehearsalAt: '2026-09-19T22:30:00.000Z',
          minister: 'Ana',
        ),
      ],
    );

    expect(find.textContaining('· MINHA ESCALA'), findsOneWidget);
    expect(find.text('Domingo,\n20 de setembro'), findsOneWidget);
    // Uma função, um selo.
    expect(find.text('Vocal'), findsOneWidget);
    expect(find.text('Violão'), findsOneWidget);
    // Quem ministra, no lugar da contagem de músicas.
    expect(find.text('MINISTRANTE'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('MÚSICAS'), findsNothing);
    expect(find.text('ENSAIO'), findsOneWidget);
    // Em 400 os três não cabem numa linha (a fonte dos testes é larga): na
    // tabela, o ensaio sai numa linha só.
    expect(find.text('Sábado · 19:30'), findsOneWidget);
    // O cartão inteiro abre a escala; o botão "Ver escala" repetia a porta.
    expect(find.text('Ver escala'), findsNothing);
  });

  testWidgets('sem ensaio, nenhuma linha de ensaio — não se inventa ausência',
      (tester) async {
    await _pumpHome(
      tester,
      events: [
        _event(
          id: 'e1',
          startsAt: '2026-09-13T12:00:00.000Z',
          assignments: _group('Vocal', ['Simon']),
        ),
      ],
    );

    expect(find.text('Sem ensaio'), findsNothing);
    expect(find.textContaining('Ensaio'), findsNothing);
  });

  testWidgets('quem ministra sou eu: "Você"; sem ministrante, nada',
      (tester) async {
    await _pumpHome(
      tester,
      events: [
        _event(
          id: 'e1',
          startsAt: '2026-09-13T12:00:00.000Z',
          assignments: _group('Vocal', ['Simon']),
          minister: 'Simon',
        ),
      ],
    );
    expect(find.text('MINISTRANTE'), findsOneWidget);
    expect(find.text('Você'), findsOneWidget);
  });

  testWidgets('sem ministrante, nenhuma linha de ministrante', (tester) async {
    await _pumpHome(
      tester,
      events: [
        _event(
          id: 'e1',
          startsAt: '2026-09-13T12:00:00.000Z',
          assignments: _group('Vocal', ['Simon']),
        ),
      ],
    );
    expect(find.text('MINISTRANTE'), findsNothing);
  });

  testWidgets('sem participação minha, o estado é acolhedor e não erro',
      (tester) async {
    await _pumpHome(
      tester,
      events: [_event(id: 'e1', startsAt: '2026-09-13T12:00:00.000Z')],
    );

    // Continua sendo a manchete violeta: ficar de fora do próximo domingo é o
    // estado normal de metade da equipe, não uma falha da tela.
    expect(find.byType(AppHeroCard), findsOneWidget);
    expect(find.text('Você está livre por enquanto'), findsOneWidget);
    expect(
      find.text('Não encontramos nenhuma participação sua nas próximas escalas.'),
      findsOneWidget,
    );
    expect(find.text('Ver agenda da equipe'), findsOneWidget);
    expect(find.textContaining('erro'), findsNothing);
  });

  testWidgets('equipe sem escala nenhuma recebe outra frase', (tester) async {
    await _pumpHome(tester, events: const []);

    expect(find.text('Nada marcado por enquanto'), findsOneWidget);
    expect(find.text('Você está livre por enquanto'), findsNothing);
    // Quem gerencia sai pelo botão Nova escala da tela: o cartão não repete
    // a mesma ação (eram três portas para criar escala).
    expect(find.text('Nova escala'), findsOneWidget);
    expect(find.text('Criar escala'), findsNothing);
    expect(find.text('Próximas escalas'), findsNothing);
  });

  testWidgets('a Home não repete a lista da agenda, e diz só "e depois"',
      (tester) async {
    await _pumpHome(
      tester,
      events: [
        _event(
          id: 'e1',
          startsAt: '2026-09-13T12:00:00.000Z',
          assignments: _group('Vocal', ['Simon']),
        ),
        // A equipe toca no dia 20 sem o Simon: essa data não é assunto da
        // Home, e mostrá-la aqui era a agenda em miniatura.
        _event(id: 'e2', startsAt: '2026-09-20T12:00:00.000Z'),
        _event(
          id: 'e3',
          startsAt: '2026-09-27T12:00:00.000Z',
          assignments: _group('Baixo', ['Simon']),
        ),
      ],
    );

    expect(find.text('Próximas escalas'), findsNothing);
    expect(find.text('Domingo, 20 de setembro'), findsNothing);
    // A seguinte EM QUE ELE ENTRA, numa linha dentro da manchete.
    expect(find.text('E depois: Domingo, 27 de setembro'), findsOneWidget);
  });

  testWidgets('sem segunda escala minha, a manchete não ganha linha nenhuma',
      (tester) async {
    await _pumpHome(
      tester,
      events: [
        _event(
          id: 'e1',
          startsAt: '2026-09-13T12:00:00.000Z',
          assignments: _group('Vocal', ['Simon']),
        ),
        _event(id: 'e2', startsAt: '2026-09-20T12:00:00.000Z'),
      ],
    );

    expect(find.textContaining('E depois:'), findsNothing);
  });

  testWidgets('abaixo da manchete, só atalhos em dois grupos', (tester) async {
    await _pumpHome(
      tester,
      events: const [],
      openSuggestions: 3,
    );

    expect(find.text('LIDERANÇA'), findsOneWidget);
    expect(find.text('MINHA PARTICIPAÇÃO'), findsOneWidget);
    expect(find.text('Avisos'), findsOneWidget);
    expect(find.text('Nada pendente'), findsOneWidget);
    expect(find.text('Rascunhos'), findsOneWidget);
    // O selo é o mesmo da aba Equipe, com o mesmo provider por trás.
    expect(find.text('Sugestões'), findsOneWidget);
    expect(find.text('3 para responder'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Minhas escalas'), findsOneWidget);
    expect(find.text('Minha disponibilidade'), findsOneWidget);
    expect(find.text('Músicas novas'), findsOneWidget);
    expect(find.text('Tudo no Pauta'), findsOneWidget);
    // Repertório saiu da Home: mora em "Tudo no Pauta" e na aba Equipe.
    expect(find.text('Repertório'), findsNothing);

    await tester.tap(find.text('Sugestões'));
    await tester.pumpAndSettle();
    expect(find.text('tela das sugestões'), findsOneWidget);
  });

  testWidgets('"Avaliar escalas" conta as recentes e abre no mês da última',
      (tester) async {
    await _pumpHome(
      tester,
      events: const [],
      pendingReviews: [
        // 01/09 às 01:00 UTC ainda é 31 de agosto em São Paulo.
        PendingReview(eventId: 'r1', startsAt: DateTime.utc(2026, 9, 1, 1)),
        PendingReview(eventId: 'r2', startsAt: DateTime.utc(2026, 8, 30, 12)),
      ],
    );

    expect(find.text('Avaliar escalas'), findsOneWidget);
    expect(find.text('2 para avaliar'), findsOneWidget);
    // O aviso por escala saiu de Avisos: o atalho é o lugar.
    expect(find.text('Nada pendente'), findsOneWidget);

    await tester.tap(find.text('Avaliar escalas'));
    await tester.pumpAndSettle();
    expect(find.text('avaliações 2026-08'), findsOneWidget);
  });

  testWidgets('"Tudo no Pauta" abre a folha com busca', (tester) async {
    await _pumpHome(tester, events: const [], role: 'MEMBER');

    await tester.tap(find.text('Tudo no Pauta'));
    await tester.pumpAndSettle();
    expect(find.text('Metrônomo'), findsOneWidget);
    expect(find.text('Repertório'), findsOneWidget);
    // O grupo da liderança é de quem lidera.
    expect(find.text('Regras da escala'), findsNothing);

    await tester.enterText(find.byType(TextField), 'bpm');
    await tester.pump();
    expect(find.text('Metrônomo'), findsOneWidget);
    expect(find.text('Repertório'), findsNothing);
  });

  testWidgets('o atalho de disponibilidade abre a tela que já existe',
      (tester) async {
    await _pumpHome(tester, events: const [], role: 'MEMBER');

    await tester.tap(find.text('Minha disponibilidade'));
    await tester.pumpAndSettle();
    expect(find.text('minha disponibilidade'), findsOneWidget);
  });

  testWidgets('quem não gerencia não vê "Nova escala"', (tester) async {
    await _pumpHome(tester, events: const [], role: 'MEMBER');

    expect(find.text('Nova escala'), findsNothing);
    // Nem a saída de líder no estado vazio.
    expect(find.text('Criar escala'), findsNothing);
    expect(find.text('Ver agenda da equipe'), findsOneWidget);
    // Nem o grupo da liderança, com avisos, rascunhos e sugestões.
    expect(find.text('LIDERANÇA'), findsNothing);
    expect(find.text('Sugestões'), findsNothing);
  });

  testWidgets('quem gerencia recebe o botão de criar escala', (tester) async {
    await _pumpHome(
      tester,
      events: [
        _event(
          id: 'e1',
          startsAt: '2026-09-13T12:00:00.000Z',
          assignments: _group('Vocal', ['Simon']),
        ),
      ],
    );

    expect(find.text('Nova escala'), findsOneWidget);
  });

  testWidgets('a Home não estoura em nenhuma das larguras da lista',
      (tester) async {
    for (final width in [375.0, 600.0, 768.0, 1024.0, 1440.0]) {
      await _pumpHome(
        tester,
        size: Size(width, 1000),
        events: [
          _event(
            id: 'e1',
            startsAt: '2026-09-13T12:00:00.000Z',
            assignments: _group('Vocal', ['Simon']),
          ),
          _event(id: 'e2', startsAt: '2026-09-20T12:00:00.000Z'),
        ],
      );
      expect(tester.takeException(), isNull, reason: 'largura $width');
    }
  });

  testWidgets('músicas novas: a contagem no atalho e a lista no toque',
      (tester) async {
    MyLearningSong song(String id, String title, String team,
            {bool learning = false,}) =>
        MyLearningSong(
          songId: id,
          title: title,
          teamId: team,
          teamName: team == 't1' ? 'Louvor SIBB' : 'Coral',
          learning: learning,
        );
    await _pumpHome(
      tester,
      events: const [],
      role: 'MEMBER',
      learning: [
        song('s1', 'Louvores e Honras', 't1', learning: true),
        song('s2', 'Santo', 't1'),
        song('s3', 'Obrigado Jesus', 't2'),
      ],
    );

    // Para o integrante também: estudar a música nova é de quem canta, em
    // qualquer equipe.
    expect(find.text('2 novas · 1 em aprendizado'), findsOneWidget);
    expect(find.text('Santo'), findsNothing);

    await tester.tap(find.text('Músicas novas'));
    await tester.pumpAndSettle();
    expect(find.text('Em aprendizado · Louvor SIBB'), findsOneWidget);
    expect(find.text('Nova · Coral'), findsOneWidget);

    await tester.tap(find.text('Santo'));
    await tester.pumpAndSettle();
    expect(find.text('detalhe da música'), findsOneWidget);
  });

  testWidgets('disponibilidade: convida só enquanto adianta', (tester) async {
    await _pumpHome(
      tester,
      events: const [],
      availability: (
        month: DateTime(2026, 10),
        markedDays: const [],
        publishedDays: const [],
        allFree: false,
      ),
    );
    expect(find.text('Algum dia em outubro que você não pode?'), findsOneWidget);
  });

  testWidgets('sem música nova, o atalho continua no lugar e diz isso',
      (tester) async {
    await _pumpHome(tester, events: const []);

    expect(find.text('Músicas novas'), findsOneWidget);
    expect(find.text('Nada novo agora'), findsOneWidget);
  });
}

Future<void> _pumpHome(
  WidgetTester tester, {
  required List<Event> events,
  Size size = const Size(400, 1400),
  String role = 'OWNER',
  int openSuggestions = 0,
  List<MyLearningSong> learning = const [],
  AvailabilityMonth? availability,
  List<PendingReview> pendingReviews = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();

  final router = GoRouter(
    initialLocation: '/inicio',
    routes: [
      GoRoute(path: '/inicio', builder: (_, __) => const HomeScreen()),
      for (final route in const {
        '/agenda': 'tela da agenda',
        '/agenda/novo': 'nova escala',
        '/equipe/musicas': 'tela do repertório',
        '/equipe/sugestoes': 'tela das sugestões',
        '/disponibilidade': 'minha disponibilidade',
      }.entries)
        GoRoute(
          path: route.key,
          builder: (_, __) => Scaffold(body: Text(route.value)),
        ),
      GoRoute(
        path: '/agenda/:eventId',
        builder: (_, __) => const Scaffold(body: Text('detalhe da escala')),
      ),
      GoRoute(
        path: '/equipe/avaliacoes',
        builder: (_, state) => Scaffold(
          body: Text('avaliações ${state.uri.queryParameters['mes']}'),
        ),
      ),
      GoRoute(
        path: '/equipe/musicas/:songId',
        builder: (_, __) => const Scaffold(body: Text('detalhe da música')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        // A quarta anterior às escalas do arquivo. Com o relógio de verdade,
        // em 19/09/2026 a escala do dia 20 virou "AMANHÃ · MINHA PRÓXIMA
        // ESCALA" e o teste da manchete quebrou.
        homeClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 9, 9, 16),
        ),
        eventsProvider.overrideWith(
          (ref, query) async => CachedValue(data: events, fromCache: false),
        ),
        openSuggestionCountProvider.overrideWith(
          (ref, teamId) async => openSuggestions,
        ),
        myLearningSongsProvider.overrideWith((ref) async => learning),
        pendingReviewsProvider.overrideWith(
          (ref, teamId) async => pendingReviews,
        ),
        myAvailabilityMonthProvider.overrideWith(
          (ref, teamId) => availability == null
              ? Completer<AvailabilityMonth>().future
              : Future.value(availability),
        ),
        // As boas-vindas dos integrantes têm teste próprio
        // (`onboarding_tour_test.dart`); aqui a Home é lida sem elas.
        memberOnboardingDueProvider.overrideWith((ref) async => false),
        authControllerProvider.overrideWith(
          (ref) => _FakeAuthController(
            ref,
            AuthState.signedIn(
              const AuthUser(
                id: '1',
                name: 'Simon',
                email: 'simon@teste.com',
                mustChangePassword: false,
              ),
              [
                TeamSummary(
                  membershipId: 'm-Simon',
                  teamId: 't1',
                  name: 'Louvor SIBB',
                  role: role,
                  displayName: 'Simon',
                ),
              ],
            ),
          ),
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Event _event({
  required String id,
  required String startsAt,
  String status = 'PUBLISHED',
  String? rehearsalAt,
  List<Map<String, dynamic>> assignments = const [],
  List<Map<String, dynamic>> services = const [],
  String? minister,
}) =>
    Event.fromJson({
      'id': id,
      'teamId': 't1',
      'title': null,
      'startsAt': startsAt,
      'rehearsalAt': rehearsalAt,
      'location': null,
      'notes': null,
      'colorPalette': null,
      'status': status,
      'timezone': 'America/Sao_Paulo',
      'assignments': assignments,
      'services': services,
      'songs': const [],
      'minister': minister == null
          ? null
          : {'membershipId': 'm-$minister', 'displayName': minister},
    });

Map<String, dynamic> _service({
  required String id,
  required String startsAt,
  String label = 'Culto',
  int? songs,
}) =>
    {
      'id': id,
      'label': label,
      'startsAt': startsAt,
      if (songs != null) 'songCount': songs,
    };

List<Map<String, dynamic>> _group(String name, List<String> people) => [
      {
        'positionId': 'p-$name',
        'positionName': name,
        'sortOrder': 0,
        'members': [
          for (final p in people)
            {
              'id': 'a-$name-$p',
              'membershipId': 'm-$p',
              'displayName': p,
              'note': null,
              'isRegisteredForPosition': true,
            },
        ],
      },
    ];

class _FakeAuthController extends AuthController {
  _FakeAuthController(super.ref, this._initial);

  final AuthState _initial;

  @override
  Future<void> bootstrap() async {
    state = _initial;
  }
}
