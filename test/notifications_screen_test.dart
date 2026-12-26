import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/core/network/api_exception.dart';
import 'package:louvor_app/core/push/push_coordinator.dart';
import 'package:louvor_app/core/push/push_service.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/auth/application/auth_controller.dart';
import 'package:louvor_app/features/auth/domain/auth_models.dart';
import 'package:louvor_app/features/notifications/data/notification_repository.dart';
import 'package:louvor_app/features/notifications/domain/app_notification.dart';
import 'package:louvor_app/features/notifications/presentation/notification_bell.dart';
import 'package:louvor_app/features/notifications/presentation/notification_choices_screen.dart';
import 'package:louvor_app/features/notifications/presentation/notifications_screen.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  test('separa por dia civil, sem trecho vazio', () {
    final now = DateTime(2026, 12, 25, 1);
    final sections = notificationSections(
      [
        _item('a', DateTime(2026, 12, 25, 0, 5)),
        _item('b', DateTime(2026, 12, 24, 23, 59)),
        _item('c', DateTime(2026, 12, 19)),
        _item('d', DateTime(2026, 12, 18, 23)),
      ],
      now,
    );
    expect(
      [for (final s in sections) (s.title, s.items.map((i) => i.id).join())],
      [('Hoje', 'a'), ('Últimos 7 dias', 'bc'), ('Mais antigas', 'd')],
    );
    expect(notificationSections(const [], now), isEmpty);
  });

  testWidgets('o sino mostra quantas são novas e zera ao abrir a lista',
      (tester) async {
    final repository = _FakeRepository([
      _item('a', DateTime.now(), unread: true),
      _item('b', DateTime.now()),
    ]);
    await _pump(
      tester,
      const Column(
        children: [NotificationBell(), Expanded(child: NotificationsScreen())],
      ),
      repository: repository,
    );
    expect(repository.reads, 1);
    expect(find.text('Notificação a'), findsOneWidget);
    // O destaque fica nesta visita, mesmo com tudo já marcado como lido.
    expect(find.bySemanticsLabel(RegExp('Nova')), findsOneWidget);
    expect(find.byTooltip('Notificações'), findsOneWidget);
  });

  testWidgets('tocar abre a rota do aviso, com a equipe dele', (tester) async {
    final coordinator = _FakeCoordinator();
    await _pump(
      tester,
      const NotificationsScreen(),
      repository: _FakeRepository([_item('a', DateTime.now())]),
      coordinator: coordinator,
    );
    await tester.tap(find.text('Notificação a'));
    expect(coordinator.opened?.route, '/agenda/a');
    expect(coordinator.opened?.teamId, 't2');
    expect(coordinator.keptBack, isTrue);
  });

  testWidgets('lista vazia e erro', (tester) async {
    await _pump(
      tester,
      const NotificationsScreen(),
      repository: _FakeRepository(const []),
    );
    expect(find.text('Nenhuma notificação'), findsOneWidget);

    await _pump(
      tester,
      const NotificationsScreen(),
      repository: _FakeRepository(null),
    );
    expect(find.text('Sem conexão.'), findsOneWidget);
  });

  testWidgets('desligar um tipo preserva os outros, e religar o tira',
      (tester) async {
    final auth = await _pump(
      tester,
      const NotificationChoicesScreen(),
      muted: const ['KUDOS'],
    );
    await tester.tap(find.text('Músicas da escala'));
    await tester.pumpAndSettle();
    expect(auth().saved, ['KUDOS', 'SONGS']);

    await tester.tap(find.text('Elogios e parabéns'));
    await tester.pumpAndSettle();
    expect(auth().saved, ['SONGS']);
  });

  testWidgets('falha ao salvar mantém o interruptor e avisa', (tester) async {
    final auth = await _pump(tester, const NotificationChoicesScreen());
    auth().fail = true;
    await tester.tap(find.text('Músicas da escala'));
    await tester.pumpAndSettle();
    expect(find.text('Sem conexão.'), findsOneWidget);
    expect(
      tester.widgetList<Switch>(find.byType(Switch)).every((s) => s.value),
      isTrue,
    );
  });

  testWidgets('Liderança só aparece para quem lidera', (tester) async {
    await _pump(tester, const NotificationChoicesScreen(), role: 'MEMBER');
    expect(find.text('Liderança'), findsNothing);
    await _pump(tester, const NotificationChoicesScreen(), role: 'LEADER');
    expect(find.text('Liderança'), findsOneWidget);
  });
}

AppNotification _item(String id, DateTime sentAt, {bool unread = false}) =>
    AppNotification(
      id: id,
      kind: 'SETLIST_READY',
      title: 'Notificação $id',
      route: '/agenda/$id',
      teamId: 't2',
      teamName: 'Louvor',
      sentAt: sentAt,
      unread: unread,
    );

Future<_FakeAuth Function()> _pump(
  WidgetTester tester,
  Widget child, {
  _FakeRepository? repository,
  _FakeCoordinator? coordinator,
  String role = 'OWNER',
  List<String> muted = const [],
}) async {
  tester.view.physicalSize = const Size(400, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late _FakeAuth auth;
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        notificationRepositoryProvider
            .overrideWithValue(repository ?? _FakeRepository(const [])),
        if (coordinator != null)
          pushCoordinatorProvider.overrideWithValue(coordinator),
        authControllerProvider.overrideWith(
          (ref) => auth = _FakeAuth(ref, role, muted),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return () => auth;
}

class _FakeRepository implements NotificationRepository {
  _FakeRepository(this.items);

  final List<AppNotification>? items;
  int reads = 0;

  @override
  Future<List<AppNotification>> list() async =>
      items ?? (throw const ApiException('Sem conexão.'));

  @override
  Future<int> unreadCount() async =>
      reads > 0 ? 0 : (items ?? const []).where((i) => i.unread).length;

  @override
  Future<void> markAllRead() async => reads++;
}

class _FakeCoordinator implements PushCoordinator {
  PushTap? opened;
  bool? keptBack;

  @override
  void open(PushTap tap, {bool keepBack = false}) {
    opened = tap;
    keptBack = keepBack;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth extends AuthController {
  _FakeAuth(super.ref, String role, List<String> muted) {
    state = _signedIn(role, muted);
  }

  List<String>? saved;
  bool fail = false;

  static AuthState _signedIn(String role, List<String> muted) =>
      AuthState.signedIn(
        AuthUser(
          id: '1',
          name: 'Simon',
          email: 'simon@teste.com',
          mustChangePassword: false,
          mutedNotifications: muted,
        ),
        [
          TeamSummary(
            membershipId: 'm1',
            teamId: 't1',
            name: 'Louvor',
            role: role,
            displayName: 'Simon',
          ),
        ],
      );

  @override
  Future<void> updateProfile({
    String? name,
    String? email,
    Object? birthDate,
    Object? gender,
    bool? pushEnabled,
    List<String>? mutedNotifications,
  }) async {
    if (fail) throw const ApiException('Sem conexão.');
    saved = mutedNotifications;
    state = _signedIn('OWNER', mutedNotifications!);
  }

  @override
  Future<void> bootstrap() async {}
}
