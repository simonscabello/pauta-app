import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/network/dio_client.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/features/auth/application/auth_controller.dart';
import 'package:louvor_app/features/auth/domain/auth_models.dart';
import 'package:louvor_app/features/events/application/attendance_queue.dart';
import 'package:louvor_app/features/events/application/offline_sync_coordinator.dart';
import 'package:louvor_app/features/events/data/event_repository.dart';
import 'package:louvor_app/features/events/presentation/event_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const service = ('e1', AttendanceKind.service);
const rehearsal = ('e1', AttendanceKind.rehearsal);
const refused = 'Esta escala já aconteceu.';
const eventJson = {
  'id': 'e1',
  'teamId': 't1',
  'status': 'PUBLISHED',
  'startsAt': '2027-01-01T12:00:00Z',
};

class _Auth extends AuthController {
  _Auth(super.ref) {
    signIn('A');
  }

  @override
  Future<void> bootstrap() async {}

  void signIn(String id) {
    state = AuthState.signedIn(
      AuthUser(
        id: id,
        name: id,
        email: '$id@teste.com',
        mustChangePassword: false,
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  late SharedPreferences prefs;
  late List<RequestOptions> puts;
  late int status;
  Completer<void>? entered;
  Completer<void>? release;

  setUp(() async {
    status = 0;
    entered = release = null;
    puts = [];
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    final dio = Dio();
    addTearDown(dio.close);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (options.method == 'PUT') {
            puts.add(options);
            if (release != null) {
              entered!.complete();
              await release!.future;
            }
          }
          if (status == 0) {
            return handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              ),
            );
          }
          if (status >= 400) {
            return handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.badResponse,
                response: Response(
                  requestOptions: options,
                  statusCode: status,
                  data: {
                    'message':
                        status == 404 ? 'Escala não encontrada.' : refused,
                  },
                ),
              ),
            );
          }
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: status,
              data: {
                ...eventJson,
                'confirmations': [
                  {'membershipId': 'm1', 'status': 'DECLINED'},
                ],
              },
            ),
          );
        },
      ),
    );
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        dioProvider.overrideWithValue(dio),
        authControllerProvider.overrideWith(_Auth.new),
      ],
    );
    addTearDown(container.dispose);
  });

  AttendanceQueue queue() => container.read(attendanceQueueProvider.notifier);
  AttendanceEntries entries() => container.read(attendanceQueueProvider);

  test(
      'a última escolha sobrevive à reabertura, culto e ensaio são independentes',
      () async {
    await queue().submit(service, true);
    await queue().submit(service, false);
    status = 503;
    await queue().submit(rehearsal, true);
    container.invalidate(attendanceQueueProvider);
    expect(entries()[service]?.answer, false);
    expect(entries()[rehearsal]?.answer, true);
    final cache = container.read(readCacheProvider);
    await cache.saveEvent('e1', eventJson);
    await cache.saveAgenda('t1', 'upcoming', [eventJson]);
    puts.clear();
    status = 200;
    final coordinator = container.read(offlineSyncCoordinatorProvider);
    await Future.wait([coordinator.syncIfDue(), queue().flush()]);
    expect(puts.map((r) => r.path), [
      '/events/e1/confirmation',
      '/events/e1/rehearsal-attendance',
    ]);
    expect(puts.map((r) => r.data), [
      {'status': 'DECLINED'},
      {'attending': true},
    ]);
    expect(entries(), isEmpty);
    expect(cache.readAttendance('A'), isEmpty);
    expect(
      cache.readEvent('e1')!.data['confirmations'].single['status'],
      'DECLINED',
    );
    expect(
      cache.readAgenda('t1', 'upcoming')!.data.single['confirmations'],
      cache.readEvent('e1')!.data['confirmations'],
    );
  });

  testWidgets(
      '4xx retira da fila e explica a recusa mesmo se o detalhe der 404',
      (tester) async {
    await tester.runAsync(() async {
      await queue().submit(service, false);
      status = 409;
      await queue().flush();
      status = 404;
    });
    expect(entries()[service]?.answer, isNull);
    expect(entries()[service]?.error, refused);
    container.invalidate(attendanceQueueProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: EventDetailScreen(eventId: 'e1')),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Sua resposta de presença não foi enviada'),
      findsOneWidget,
    );
    expect(find.text(refused), findsOneWidget);
    await tester.tap(find.text('Entendi'));
    await tester.pumpAndSettle();
    expect(entries(), isEmpty);
    expect(puts, hasLength(2));
  });

  test('429 mantém as respostas na fila e para o envio', () async {
    status = 503;
    await queue().submit(service, true);
    await queue().submit(rehearsal, true);
    puts.clear();
    status = 429;
    await queue().flush();
    expect(puts, hasLength(1));
    expect(entries()[service]?.answer, true);
    expect(entries()[rehearsal]?.answer, true);
  });

  test('4xx na primeira tentativa não vira pendência', () async {
    status = 403;
    await queue().submit(service, true);
    expect(entries()[service]?.error, refused);
    await queue().flush();
    expect(puts, hasLength(1));
  });

  test('entrar com outra conta não carrega pendências de uma sessão expirada',
      () async {
    await queue().submit(service, true);
    final auth = container.read(authControllerProvider.notifier) as _Auth;
    auth.signIn('B');
    status = 200;
    await queue().flush();
    expect(entries(), isEmpty);
    expect(puts, hasLength(1));
    auth.signIn('A');
    expect(entries()[service]?.answer, true);
  });

  test('clearAll invalida a fila em memória antes de a sessão sair da tela',
      () async {
    await queue().submit(service, true);
    final oldQueue = queue();
    await container.read(readCacheProvider).clearAll();
    status = 200;
    await oldQueue.flush();
    expect(puts, hasLength(1));
    expect(container.read(readCacheProvider).readAttendance('A'), isEmpty);
  });

  test('logout descarta envios agendados e ignora a resposta tardia', () async {
    await queue().submit(service, true);
    await queue().submit(rehearsal, true);
    puts.clear();
    entered = Completer<void>();
    release = Completer<void>();
    final oldQueue = queue();
    final flushing = oldQueue.flush();
    await entered!.future;
    final lateEdit = oldQueue.submit(rehearsal, false);
    final auth = container.read(authControllerProvider.notifier) as _Auth;
    await auth.logout();
    auth.signIn('B');
    final current = puts.single.extra['sessionCurrent'] as bool Function();
    expect(current(), isFalse);
    release!.complete();
    await Future.wait([flushing, lateEdit, queue().flush()]);
    expect(puts, hasLength(1));
    expect(entries(), isEmpty);
    expect(container.read(readCacheProvider).readAttendance('A'), isEmpty);
  });
}
