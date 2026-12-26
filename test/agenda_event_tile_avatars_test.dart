import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/events/presentation/agenda_event_tile.dart';
import 'package:louvor_app/shared/widgets/app_avatar.dart';
import 'package:louvor_app/shared/widgets/app_avatar_stack.dart';
import 'package:louvor_app/shared/widgets/app_group.dart';
import 'package:louvor_app/shared/widgets/brand_avatar.dart';
import 'package:timezone/data/latest.dart' as tzdata;

Event _event({
  String? title,
  String? rehearsalAt,
  String status = 'PUBLISHED',
  List<Map<String, dynamic>> assignments = const [],
}) =>
    Event.fromJson({
      'id': 'e1',
      'teamId': 't1',
      'title': title,
      'startsAt': '2026-12-27T12:00:00.000Z',
      'rehearsalAt': rehearsalAt,
      'location': null,
      'notes': null,
      'colorPalette': null,
      'status': status,
      'timezone': 'America/Sao_Paulo',
      'assignments': assignments,
      'services': const [
        {
          'id': 'sv1',
          'label': 'Manhã',
          'startsAt': '2026-12-27T12:00:00.000Z',
          'songCount': 4,
        },
        {
          'id': 'sv2',
          'label': 'Noite',
          'startsAt': '2026-12-27T22:00:00.000Z',
          'songCount': 0,
        },
      ],
      'songs': const [],
    });

Map<String, dynamic> _group(
  String position,
  List<({String id, String name, String? avatarUrl})> members,
) =>
    {
      'positionId': 'p-$position',
      'positionName': position,
      'sortOrder': 0,
      'members': [
        for (final m in members)
          {
            'id': 'a-$position-${m.id}',
            'membershipId': m.id,
            'displayName': m.name,
            'note': null,
            'isRegisteredForPosition': true,
            if (m.avatarUrl != null) 'avatarUrl': m.avatarUrl,
          },
      ],
    };

Future<void> _pumpTile(
  WidgetTester tester, {
  required Event event,
  String membershipId = 'm-simon',
  bool wide = false,
  Size size = const Size(390, 600),
  double textScale = 1.0,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: AppGroup(
              dividerIndent: AppGroup.textIndent,
              children: [
                CompactScheduleTile(
                  event: event,
                  canManage: true,
                  membershipId: membershipId,
                  wide: wide,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    tzdata.initializeTimeZones();
    await initializeDateFormatting('pt_BR');
  });

  testWidgets('não repete quem acumula funções e coloca você na frente',
      (tester) async {
    final event = _event(
      assignments: [
        _group('Vocal', [
          (id: 'm-ana', name: 'Ana', avatarUrl: null),
          (id: 'm-bruno', name: 'Bruno', avatarUrl: null),
        ]),
        _group('Guitarra', [
          (id: 'm-simon', name: 'Simon', avatarUrl: null),
        ]),
        _group('Violão', [
          // Simon e Ana repetidos em outra função.
          (id: 'm-simon', name: 'Simon', avatarUrl: null),
          (id: 'm-ana', name: 'Ana', avatarUrl: null),
        ]),
      ],
    );

    final semantics = tester.ensureSemantics();
    await _pumpTile(tester, event: event, membershipId: 'm-simon');

    final stack = tester.widget<AppAvatarStack>(find.byType(AppAvatarStack));
    expect(stack.people.map((p) => p.name).toList(), ['Simon', 'Ana', 'Bruno']);
    expect(find.byType(BrandAvatar), findsNWidgets(3));
    expect(find.textContaining('+'), findsNothing);

    // Um único rótulo de acessibilidade com todos os nomes na ordem certa, sem
    // anunciar o "+N" nem cada avatar em separado.
    expect(stack.semanticsLabel, 'Na escala: Simon, Ana e Bruno');
    final node = tester.getSemantics(find.byType(AppAvatarStack));
    expect(node.label, contains('Na escala: Simon, Ana e Bruno'));
    semantics.dispose();
  });

  testWidgets('aplica o teto com +N quando há mais pessoas que o limite',
      (tester) async {
    final event = _event(
      assignments: [
        _group('Vocal', [
          (id: 'm-1', name: 'Ana', avatarUrl: null),
          (id: 'm-2', name: 'Bruno', avatarUrl: null),
          (id: 'm-3', name: 'Carla', avatarUrl: null),
        ]),
        _group('Banda', [
          (id: 'm-4', name: 'Davi', avatarUrl: null),
          (id: 'm-5', name: 'Elisa', avatarUrl: null),
          (id: 'm-6', name: 'Felipe', avatarUrl: null),
          (id: 'm-7', name: 'Gabi', avatarUrl: null),
        ]),
      ],
    );

    final semantics = tester.ensureSemantics();
    await _pumpTile(tester, event: event, membershipId: 'm-outro');

    expect(find.byType(AppAvatar), findsNWidgets(4));
    expect(find.text('+3'), findsOneWidget);
    expect(
      tester.widget<AppAvatarStack>(find.byType(AppAvatarStack)).semanticsLabel,
      'Na escala: Ana, Bruno, Carla, Davi, Elisa, Felipe e Gabi',
    );
    final node = tester.getSemantics(find.byType(AppAvatarStack));
    expect(
      node.label,
      contains('Na escala: Ana, Bruno, Carla, Davi, Elisa, Felipe e Gabi'),
    );
    expect(node.label, isNot(contains('+3')));
    semantics.dispose();
  });

  testWidgets('escala sem ninguém não desenha pilha de rostos', (tester) async {
    await _pumpTile(tester, event: _event());

    expect(find.byType(AppAvatarStack), findsNothing);
    expect(find.byType(AppAvatar), findsNothing);
  });

  testWidgets('mostra os rostos também na arrumação larga', (tester) async {
    final event = _event(
      title: 'Culto de Natal',
      rehearsalAt: '2026-12-26T22:00:00.000Z',
      assignments: [
        _group('Vocal', [
          (id: 'm-ana', name: 'Ana', avatarUrl: null),
          (id: 'm-simon', name: 'Simon', avatarUrl: null),
        ]),
      ],
    );

    await _pumpTile(
      tester,
      event: event,
      wide: true,
      size: const Size(1024, 600),
    );

    final stack = tester.widget<AppAvatarStack>(find.byType(AppAvatarStack));
    expect(stack.people.map((p) => p.name).toList(), ['Simon', 'Ana']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('não estoura em 320px com fonte em 1,3 e pilha no teto',
      (tester) async {
    final event = _event(
      title: 'Culto Especial de Ação de Graças',
      rehearsalAt: '2026-12-26T22:00:00.000Z',
      status: 'DRAFT',
      assignments: [
        _group('Vocal', [
          (id: 'm-1', name: 'Ana', avatarUrl: null),
          (id: 'm-2', name: 'Bruno', avatarUrl: null),
          (id: 'm-simon', name: 'Simon', avatarUrl: null),
        ]),
        _group('Guitarra', [
          (id: 'm-simon', name: 'Simon', avatarUrl: null),
          (id: 'm-4', name: 'Davi', avatarUrl: null),
        ]),
        _group('Bateria', [
          (id: 'm-5', name: 'Elisa', avatarUrl: null),
          (id: 'm-6', name: 'Felipe', avatarUrl: null),
          (id: 'm-7', name: 'Gabi', avatarUrl: null),
        ]),
      ],
    );

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await _pumpTile(
        tester,
        event: event,
        membershipId: 'm-simon',
        size: const Size(320, 700),
        textScale: 1.3,
        theme: theme,
      );

      expect(find.byType(AppAvatarStack), findsOneWidget);
      expect(find.text('+3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
