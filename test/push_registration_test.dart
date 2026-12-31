import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/push/push_coordinator.dart';
import 'package:louvor_app/core/push/push_service.dart';
import 'package:louvor_app/features/auth/application/auth_controller.dart';
import 'package:louvor_app/features/auth/data/auth_repository.dart';
import 'package:louvor_app/features/auth/domain/auth_models.dart';

void main() {
  late _Auth auth;
  late _Push push;
  late _Repository repository;

  Future<void> start(WidgetTester tester) async {
    push = _Push();
    repository = _Repository();
    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith((ref) => auth = _Auth()),
        pushServiceProvider.overrideWithValue(push),
        authRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    container.read(pushCoordinatorProvider);
    await tester.pump();
  }

  void resume(WidgetTester tester) {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  testWidgets('sair e entrar de novo registra o aparelho outra vez',
      (tester) async {
    await start(tester);
    auth.enter();
    await tester.pump();
    expect(repository.registered, ['token']);

    auth.leave();
    auth.enter();
    await tester.pump();
    expect(repository.registered, ['token', 'token']);
  });

  testWidgets('token que ainda não chegou é buscado na volta ao app',
      (tester) async {
    await start(tester);
    push.token = null;
    auth.enter();
    await tester.pump();
    expect(repository.registered, isEmpty);

    push.token = 'token';
    resume(tester);
    await tester.pump();
    expect(repository.registered, ['token']);

    // Registrado, não repete a cada volta.
    resume(tester);
    await tester.pump();
    expect(repository.registered, ['token']);
  });
}

class _Auth extends StateNotifier<AuthState> implements AuthController {
  _Auth() : super(const AuthState.signedOut());

  void enter() => state = AuthState.signedIn(
        const AuthUser(
          id: 'u',
          name: 'Ana',
          email: 'ana@teste.com',
          mustChangePassword: false,
        ),
      );

  void leave() => state = const AuthState.signedOut();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Push extends PushService {
  _Push() : super(FlutterLocalNotificationsPlugin());

  String? token = 'token';

  @override
  Future<void> init() async {}

  @override
  bool get isReady => true;

  @override
  Future<PushTap?> initialTap() async => null;

  @override
  Future<String?> currentToken() async => token;
}

class _Repository implements AuthRepository {
  final registered = <String>[];

  @override
  Future<void> registerDevice({
    required String token,
    required String platform,
  }) async =>
      registered.add(token);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
