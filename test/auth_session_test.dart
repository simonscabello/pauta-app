import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';
import 'package:louvor_app/core/network/api_exception.dart';
import 'package:louvor_app/core/storage/token_storage.dart';
import 'package:louvor_app/features/auth/application/auth_controller.dart';
import 'package:louvor_app/features/auth/application/biometric_service.dart';
import 'package:louvor_app/features/auth/data/auth_repository.dart';
import 'package:louvor_app/features/auth/domain/auth_models.dart';
import 'package:louvor_app/features/auth/domain/biometric_texts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryStorage extends FlutterSecureStorage {
  MemoryStorage();

  final values = <String, String>{};

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      values[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    values.remove(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sessao persiste e logout remove tokens e configuracao biometrica',
      () async {
    final secure = MemoryStorage();
    final storage = TokenStorage(secure);
    await storage.save(accessToken: 'acesso', refreshToken: 'renovacao');
    await storage.enableBiometrics('usuario-a');
    final restored = TokenStorage(secure);
    expect(await restored.readRefreshToken(), 'renovacao');
    expect(await restored.readBiometricUserId(), 'usuario-a');
    await restored.clear();
    expect(await TokenStorage(secure).readRefreshToken(), isNull);
    expect(await restored.readBiometricUserId(), isNull);
  });

  test('reinstalar no iPhone não reabre a sessão antiga', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final secure = MemoryStorage();
    final old = TokenStorage(secure);
    await old.save(accessToken: 'a', refreshToken: 'r');
    await old.enableBiometrics('usuario-a');
    await old.markBiometricOffer('usuario-a');

    final storage = TokenStorage(secure);
    await storage.forgetPreviousInstall(prefs);
    expect(secure.values, isEmpty);
    expect(await storage.readRefreshToken(), isNull);

    // Nas aberturas seguintes a sessão fica.
    await storage.save(accessToken: 'b', refreshToken: 'r2');
    final reopened = TokenStorage(secure);
    await reopened.forgetPreviousInstall(prefs);
    expect(await reopened.readRefreshToken(), 'r2');
  });

  test('refresh antigo nao pode ressuscitar sessao apos logout', () async {
    final storage = TokenStorage(MemoryStorage());
    await storage.save(accessToken: 'a', refreshToken: 'r1');
    await storage.clear();
    expect(
      await storage.saveRotatedIfCurrent(
        previousRefreshToken: 'r1',
        accessToken: 'b',
        refreshToken: 'r2',
      ),
      isFalse,
    );
    expect(await storage.readRefreshToken(), isNull);
  });

  test('plataforma sem biometria nao mostra nem executa autenticacao',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      final biometrics = BiometricService(LocalAuthentication());
      expect(await biometrics.available, isFalse);
      expect(await biometrics.confirm(), BiometricConfirmation.notConfirmed);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('no iPhone pede em português e sem o botão da senha', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final auth = _FakeLocalAuth(result: true);
      expect(
        await BiometricService(auth).confirm(),
        BiometricConfirmation.confirmed,
      );
      final ios = auth.messages!.whereType<IOSAuthMessages>().single;
      expect(ios.cancelButton, 'Cancelar');
      expect(ios.localizedFallbackTitle, isEmpty);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('Face ID bloqueado por tentativas não conta como iPhone sem biometria',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      const locked =
          LocalAuthException(code: LocalAuthExceptionCode.biometricLockout);
      final biometrics = BiometricService(
        _FakeLocalAuth(error: locked, canCheck: false),
      );
      expect(await biometrics.available, isTrue);
      expect(await biometrics.confirm(), BiometricConfirmation.lockedOut);

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(await biometrics.available, isFalse);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  group('confirm() no Android', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('pede em português, só biometria, sem toque extra no rosto',
        () async {
      final auth = _FakeLocalAuth(result: true);
      expect(
        await BiometricService(auth).confirm(),
        BiometricConfirmation.confirmed,
      );

      expect(auth.localizedReason, BiometricTexts.systemReason);
      expect(auth.biometricOnly, isTrue);
      expect(auth.sensitiveTransaction, isFalse);
      expect(auth.persistAcrossBackgrounding, isTrue);
      final android = auth.messages!.whereType<AndroidAuthMessages>().single;
      expect(android.signInTitle, 'Pauta');
      expect(android.signInHint, 'Confirme que é você');
      expect(android.cancelButton, 'Cancelar');
    });

    test('recusa sem exceção é não confirmada', () async {
      expect(
        await BiometricService(_FakeLocalAuth(result: false)).confirm(),
        BiometricConfirmation.notConfirmed,
      );
    });

    for (final code in [
      LocalAuthExceptionCode.temporaryLockout,
      LocalAuthExceptionCode.biometricLockout,
    ]) {
      test('${code.name} vira lockedOut', () async {
        final auth = _FakeLocalAuth(
          error: LocalAuthException(code: code),
        );
        expect(
          await BiometricService(auth).confirm(),
          BiometricConfirmation.lockedOut,
        );
      });
    }

    for (final error in <Object>[
      const LocalAuthException(code: LocalAuthExceptionCode.userCanceled),
      const LocalAuthException(code: LocalAuthExceptionCode.noBiometricsEnrolled),
      StateError('qualquer outra'),
    ]) {
      test('$error vira notConfirmed', () async {
        expect(
          await BiometricService(_FakeLocalAuth(error: error)).confirm(),
          BiometricConfirmation.notConfirmed,
        );
      });
    }
  });

  group('abrir sem rede', () {
    Future<AuthStatus> openWith(_OfflineAuthRepository repository) async {
      final secure = MemoryStorage();
      await TokenStorage(secure).save(accessToken: 'a', refreshToken: 'r');
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(TokenStorage(secure)),
          authRepositoryProvider.overrideWithValue(repository),
          biometricServiceProvider
              .overrideWithValue(_FakeBiometrics(available: false)),
        ],
      );
      addTearDown(container.dispose);
      container.read(authControllerProvider);
      await _settle();
      return container.read(authControllerProvider).status;
    }

    test('com a conta guardada, entra em vez de cair no login', () async {
      expect(
        await openWith(_OfflineAuthRepository(statusCode: null, cached: true)),
        AuthStatus.authenticated,
      );
    });

    test('sem conta guardada, vai para o login', () async {
      expect(
        await openWith(_OfflineAuthRepository(statusCode: null, cached: false)),
        AuthStatus.unauthenticated,
      );
    });

    test('sessão recusada pelo servidor não usa a cópia', () async {
      expect(
        await openWith(_OfflineAuthRepository(statusCode: 401, cached: true)),
        AuthStatus.unauthenticated,
      );
    });
  });

  group('trava da biometria no login por senha', () {
    Future<(MemoryStorage, ProviderContainer)> lockedSession({
      required bool biometricsAvailable,
      MemoryStorage? secure,
    }) async {
      secure ??= MemoryStorage();
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(TokenStorage(secure)),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
          biometricServiceProvider.overrideWithValue(
            _FakeBiometrics(available: biometricsAvailable),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(authControllerProvider);
      await _settle();
      return (secure, container);
    }

    Future<MemoryStorage> lockedStorage() async {
      final secure = MemoryStorage();
      final storage = TokenStorage(secure);
      await storage.save(accessToken: 'a', refreshToken: 'r');
      await storage.enableBiometrics(_user.id);
      return secure;
    }

    test('sem biometria no celular, entrar com a mesma conta desliga a trava',
        () async {
      final (secure, container) = await lockedSession(
        biometricsAvailable: false,
        secure: await lockedStorage(),
      );
      expect(container.read(authControllerProvider).status, AuthStatus.locked);

      await container
          .read(authControllerProvider.notifier)
          .login(email: _user.email, password: 'senha');
      await _settle();
      expect(await TokenStorage(secure).readBiometricUserId(), isNull);

      // A próxima abertura não para mais na trava.
      final (_, reopened) =
          await lockedSession(biometricsAvailable: false, secure: secure);
      expect(
        reopened.read(authControllerProvider).status,
        AuthStatus.authenticated,
      );
    });

    test('com biometria no celular, a mesma conta mantém a trava', () async {
      final (secure, container) = await lockedSession(
        biometricsAvailable: true,
        secure: await lockedStorage(),
      );

      await container
          .read(authControllerProvider.notifier)
          .login(email: _user.email, password: 'senha');
      await _settle();
      expect(await TokenStorage(secure).readBiometricUserId(), _user.id);
    });

    test('bloqueio por tentativas mantém a trava e a sessão', () async {
      final (secure, container) = await lockedSession(
        biometricsAvailable: true,
        secure: await lockedStorage(),
      );
      container.read(biometricServiceProvider);
      final biometrics =
          container.read(biometricServiceProvider) as _FakeBiometrics;
      biometrics.result = BiometricConfirmation.lockedOut;

      final result = await container
          .read(authControllerProvider.notifier)
          .unlockWithBiometrics();

      expect(result, BiometricUnlock.lockedOut);
      expect(container.read(authControllerProvider).status, AuthStatus.locked);
      final storage = TokenStorage(secure);
      expect(await storage.readRefreshToken(), 'r');
      expect(await storage.readBiometricUserId(), _user.id);
    });
  });
}

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

const _user = AuthUser(
  id: 'usuario-a',
  name: 'Samuel',
  email: 'samuel@teste.com',
  mustChangePassword: false,
);

class _FakeLocalAuth implements LocalAuthentication {
  _FakeLocalAuth({this.result = false, this.error, this.canCheck = true});

  final bool result;
  final Object? error;
  final bool canCheck;

  String? localizedReason;
  Iterable<AuthMessages>? messages;
  bool? biometricOnly;
  bool? sensitiveTransaction;
  bool? persistAcrossBackgrounding;

  @override
  Future<bool> get canCheckBiometrics async => canCheck;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async =>
      [BiometricType.fingerprint];

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<AuthMessages> authMessages = const [],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) async {
    this.localizedReason = localizedReason;
    messages = authMessages;
    this.biometricOnly = biometricOnly;
    this.sensitiveTransaction = sensitiveTransaction;
    this.persistAcrossBackgrounding = persistAcrossBackgrounding;
    if (error != null) throw error!;
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBiometrics extends BiometricService {
  _FakeBiometrics({required bool available})
      : _available = available,
        super(_FakeLocalAuth());

  final bool _available;
  BiometricConfirmation result = BiometricConfirmation.notConfirmed;

  @override
  Future<bool> get available async => _available;

  @override
  Future<BiometricConfirmation> confirm() async => result;
}

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<Session> login({
    required String email,
    required String password,
  }) async =>
      const Session(accessToken: 'a2', refreshToken: 'r2', user: _user);

  @override
  Future<void> logout(String refreshToken) async {}

  @override
  Future<MeResult> me() async => const MeResult(user: _user, teams: []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _OfflineAuthRepository extends _FakeAuthRepository {
  _OfflineAuthRepository({required this.statusCode, required this.cached});

  final int? statusCode;
  final bool cached;

  @override
  Future<MeResult> me() async =>
      throw ApiException('sem rede', statusCode: statusCode);

  @override
  MeResult? cachedMe() =>
      cached ? const MeResult(user: _user, teams: []) : null;
}
