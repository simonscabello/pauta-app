import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/network/dio_client.dart';
import 'package:louvor_app/core/storage/offline_policy.dart';
import 'package:louvor_app/core/storage/read_cache.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/core/theme/app_icons.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/auth/application/auth_controller.dart';
import 'package:louvor_app/features/events/application/offline_sync_coordinator.dart';
import 'package:louvor_app/features/events/data/event_repository.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/events/presentation/event_offline_status_row.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('lógica de disponibilidade offline da escala', () {
    test('classifica tudo, parte e nada guardado e formata os textos', () {
      const complete6 = EventOfflineStatus(
        eventCached: true,
        savedSongs: 6,
        totalSongs: 6,
      );
      expect(complete6.availability, EventOfflineAvailability.complete);
      expect(
        formatEventOfflineStatus(complete6),
        'Disponível sem internet · 6 músicas',
      );

      const complete1 = EventOfflineStatus(
        eventCached: true,
        savedSongs: 1,
        totalSongs: 1,
      );
      expect(complete1.availability, EventOfflineAvailability.complete);
      expect(
        formatEventOfflineStatus(complete1),
        'Disponível sem internet · 1 música',
      );

      const partial = EventOfflineStatus(
        eventCached: true,
        savedSongs: 4,
        totalSongs: 6,
      );
      expect(partial.availability, EventOfflineAvailability.partial);
      expect(
        formatEventOfflineStatus(partial),
        'Disponível sem internet · 4 de 6 músicas',
      );

      const noneSongs = EventOfflineStatus(
        eventCached: true,
        savedSongs: 0,
        totalSongs: 6,
      );
      expect(noneSongs.availability, EventOfflineAvailability.none);
      expect(formatEventOfflineStatus(noneSongs), isNull);

      // Sem a escala no cache, mesmo que músicas já existam de outra escala,
      // esta escala ainda não está disponível sem internet.
      const missingEvent = EventOfflineStatus(
        eventCached: false,
        savedSongs: 6,
        totalSongs: 6,
      );
      expect(missingEvent.availability, EventOfflineAvailability.none);
      expect(formatEventOfflineStatus(missingEvent), isNull);
    });

    test('esconde a linha em escala sem músicas e em escala passada', () {
      // 11/11/2026 01:00 UTC = 10/11/2026 22:00 em São Paulo.
      final now = DateTime.utc(2026, 11, 11, 1, 0);

      final emptyFuture = _makeEvent(
        'e-empty',
        DateTime.utc(2026, 11, 15, 12, 0),
        songIds: const [],
      );
      expect(shouldShowEventOfflineRow(emptyFuture, now: now), isFalse);

      // Ontem em São Paulo (09/11 às 20:00 local = 23:00 UTC): passada.
      final yesterday = _makeEvent(
        'e-past',
        DateTime.utc(2026, 11, 9, 23, 0),
        songIds: const ['s1'],
      );
      expect(shouldShowEventOfflineRow(yesterday, now: now), isFalse);

      // Hoje em São Paulo (10/11 às 09:00 local = 12:00 UTC): ainda aparece
      // durante o dia inteiro do culto.
      final today = _makeEvent(
        'e-today',
        DateTime.utc(2026, 11, 10, 12, 0),
        songIds: const ['s1'],
      );
      expect(shouldShowEventOfflineRow(today, now: now), isTrue);
    });

    test('ReadCache.eventOfflineStatus conta músicas distintas entre cultos',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final cache = ReadCache(prefs);
      final now = DateTime.utc(2026, 11, 10, 12, 0);

      // s1 aparece de manhã e à noite -> 2 músicas distintas (s1 e s2).
      expect(
        cache.eventOfflineStatus('e1', const ['s1', 's2', 's1']),
        const EventOfflineStatus(eventCached: false, savedSongs: 0, totalSongs: 2),
      );

      await cache.saveEvent(
        'e1',
        _eventJson('e1', now.add(const Duration(days: 2)), songIds: ['s1', 's2']),
        now: now,
      );
      await cache.saveSong('s1', {'id': 's1', 'title': 'M1'}, now: now);

      expect(
        cache.eventOfflineStatus('e1', const ['s1', 's2', 's1']),
        const EventOfflineStatus(eventCached: true, savedSongs: 1, totalSongs: 2),
      );

      await cache.saveSong('s2', {'id': 's2', 'title': 'M2'}, now: now);
      expect(
        cache.eventOfflineStatus('e1', const ['s1', 's2', 's1']),
        const EventOfflineStatus(eventCached: true, savedSongs: 2, totalSongs: 2),
      );
    });
  });

  group('OfflineSyncCoordinator.saveEventNow', () {
    test('baixa a escala e só as músicas que faltam, uma de cada vez, e atualiza revisão',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.utc(2026, 11, 10, 12, 0);
      final cache = ReadCache(prefs);

      // s1 já está guardada; escala e s2/s3 faltam.
      await cache.saveSong(
        's1',
        {'id': 's1', 'title': 'M1', 'lyrics': 'Letra 1'},
        now: now,
      );

      final requests = <String>[];
      var inFlight = 0;
      var maxConcurrent = 0;
      final dio = Dio();
      addTearDown(dio.close);
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) async {
            inFlight++;
            if (inFlight > maxConcurrent) maxConcurrent = inFlight;
            requests.add(options.path);
            await Future<void>.delayed(Duration.zero);
            inFlight--;
            if (options.path == '/events/e1') {
              return handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  statusCode: 200,
                  data: _eventJson(
                    'e1',
                    now.add(const Duration(days: 3)),
                    updatedAt: now,
                    songIds: ['s1', 's2', 's3'],
                  ),
                ),
              );
            }
            if (options.path.startsWith('/teams/t1/songs/')) {
              final id = options.path.split('/').last;
              return handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  statusCode: 200,
                  data: {'id': id, 'title': 'Música $id', 'lyrics': 'Letra'},
                ),
              );
            }
            handler.reject(DioException(requestOptions: options));
          },
        ),
      );

      final container = _createContainer(
        prefs: prefs,
        cache: cache,
        dio: dio,
        now: now,
      );
      addTearDown(container.dispose);

      final event = _makeEvent(
        'e1',
        now.add(const Duration(days: 3)),
        updatedAt: now,
        songIds: ['s1', 's2', 's3'],
      );
      final revisionBefore = container.read(offlineCacheRevisionProvider);

      final result =
          await container.read(offlineSyncCoordinatorProvider).saveEventNow(event);

      expect(result.outcome, EventOfflineSaveOutcome.completed);
      expect(
        result.status,
        const EventOfflineStatus(eventCached: true, savedSongs: 3, totalSongs: 3),
      );
      expect(requests, ['/events/e1', '/teams/t1/songs/s2', '/teams/t1/songs/s3']);
      expect(maxConcurrent, 1);
      expect(
        container.read(offlineCacheRevisionProvider),
        greaterThan(revisionBefore),
      );
    });

    test('respeita o teto de bytes da Web antes de baixar e sinaliza webLimitReached',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.utc(2026, 11, 10, 12, 0);
      final webCache = ReadCache(prefs, maxCacheBytes: 1200, maxCachedSongs: 150);

      // Escala já no cache (~400 B), faltam s1 e s2 (cada música tem ~1000 B).
      await webCache.saveEvent(
        'e1',
        _eventJson(
          'e1',
          now.add(const Duration(days: 3)),
          updatedAt: now,
          songIds: ['s1', 's2'],
        ),
        now: now,
      );

      final requestedSongs = <String>[];
      final dio = Dio();
      addTearDown(dio.close);
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path.startsWith('/teams/t1/songs/')) {
              final id = options.path.split('/').last;
              requestedSongs.add(id);
              return handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'id': id,
                    'title': 'Música $id',
                    'lyrics': 'A' * 950,
                  },
                ),
              );
            }
            handler.reject(DioException(requestOptions: options));
          },
        ),
      );

      final container = _createContainer(
        prefs: prefs,
        cache: webCache,
        dio: dio,
        now: now,
      );
      addTearDown(container.dispose);

      final event = _makeEvent(
        'e1',
        now.add(const Duration(days: 3)),
        updatedAt: now,
        songIds: ['s1', 's2'],
      );
      final result =
          await container.read(offlineSyncCoordinatorProvider).saveEventNow(event);

      // s1 coube (~400 + ~1050 >= 1200); antes de baixar s2 o teto barrou!
      expect(requestedSongs, ['s1']);
      expect(result.outcome, EventOfflineSaveOutcome.webLimitReached);
      expect(
        result.status,
        const EventOfflineStatus(eventCached: true, savedSongs: 1, totalSongs: 2),
      );
    });

    test('respeita o teto de quantidade de músicas da Web antes de baixar música nova',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.utc(2026, 11, 10, 12, 0);
      final webCache = ReadCache(
        prefs,
        maxCacheBytes: kMaxOfflineCacheBytes,
        maxCachedSongs: 2,
      );

      await webCache.saveEvent(
        'e1',
        _eventJson(
          'e1',
          now.add(const Duration(days: 3)),
          updatedAt: now,
          songIds: ['s1', 's2', 's3'],
        ),
        now: now,
      );
      await webCache.saveSong('s1', {'id': 's1', 'title': 'M1'}, now: now);
      await webCache.saveSong('s-other', {'id': 's-other', 'title': 'Outra'}, now: now);

      final requestedSongs = <String>[];
      final dio = Dio();
      addTearDown(dio.close);
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requestedSongs.add(options.path);
            handler.reject(DioException(requestOptions: options));
          },
        ),
      );

      final container = _createContainer(
        prefs: prefs,
        cache: webCache,
        dio: dio,
        now: now,
      );
      addTearDown(container.dispose);

      final event = _makeEvent(
        'e1',
        now.add(const Duration(days: 3)),
        updatedAt: now,
        songIds: ['s1', 's2', 's3'],
      );
      final result =
          await container.read(offlineSyncCoordinatorProvider).saveEventNow(event);

      // Já há 2 músicas guardadas (teto = 2): não faz nenhum GET para s2/s3.
      expect(requestedSongs, isEmpty);
      expect(result.outcome, EventOfflineSaveOutcome.webLimitReached);
      expect(
        result.status,
        const EventOfflineStatus(eventCached: true, savedSongs: 1, totalSongs: 3),
      );
    });

    test('sem internet devolve networkFailed', () async {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.utc(2026, 11, 10, 12, 0);
      final cache = ReadCache(prefs);

      final dio = Dio();
      addTearDown(dio.close);
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              ),
            );
          },
        ),
      );

      final container = _createContainer(
        prefs: prefs,
        cache: cache,
        dio: dio,
        now: now,
      );
      addTearDown(container.dispose);

      final event = _makeEvent(
        'e1',
        now.add(const Duration(days: 3)),
        updatedAt: now,
        songIds: ['s1'],
      );
      final result =
          await container.read(offlineSyncCoordinatorProvider).saveEventNow(event);

      expect(result.outcome, EventOfflineSaveOutcome.networkFailed);
    });

    test('respeita o teto de 20 GETs por passada em escala com muitas músicas',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.utc(2026, 11, 10, 12, 0);
      final cache = ReadCache(prefs);
      final songIds = [for (var i = 1; i <= 24; i++) 's$i'];

      var gets = 0;
      final dio = Dio();
      addTearDown(dio.close);
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            gets++;
            if (options.path == '/events/e-big') {
              return handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  statusCode: 200,
                  data: _eventJson(
                    'e-big',
                    now.add(const Duration(days: 3)),
                    updatedAt: now,
                    songIds: songIds,
                  ),
                ),
              );
            }
            if (options.path.startsWith('/teams/t1/songs/')) {
              final id = options.path.split('/').last;
              return handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  statusCode: 200,
                  data: {'id': id, 'title': 'Música $id', 'lyrics': 'Letra'},
                ),
              );
            }
            handler.reject(DioException(requestOptions: options));
          },
        ),
      );

      final container = _createContainer(
        prefs: prefs,
        cache: cache,
        dio: dio,
        now: now,
      );
      addTearDown(container.dispose);

      final event = _makeEvent(
        'e-big',
        now.add(const Duration(days: 3)),
        updatedAt: now,
        songIds: songIds,
      );
      final coordinator = container.read(offlineSyncCoordinatorProvider);

      // Passada 1: 1 GET da escala + 19 GETs de músicas = 20 GETs.
      final pass1 = await coordinator.saveEventNow(event);
      expect(gets, kMaxOfflineRequestsPerPass);
      expect(pass1.outcome, EventOfflineSaveOutcome.requestBudgetReached);
      expect(
        pass1.status,
        const EventOfflineStatus(
          eventCached: true,
          savedSongs: 19,
          totalSongs: 24,
        ),
      );

      // Passada 2: baixa só as 5 músicas restantes.
      gets = 0;
      final pass2 = await coordinator.saveEventNow(event);
      expect(gets, 5);
      expect(pass2.outcome, EventOfflineSaveOutcome.completed);
      expect(
        pass2.status,
        const EventOfflineStatus(
          eventCached: true,
          savedSongs: 24,
          totalSongs: 24,
        ),
      );
    });
  });

  group('EventOfflineStatusRow (widget)', () {
    testWidgets('tudo guardado exibe ícone e texto sem botão', (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.utc(2026, 11, 10, 12, 0);
      final cache = ReadCache(prefs);
      final event = _makeEvent(
        'e1',
        now.add(const Duration(days: 3)),
        updatedAt: now,
        songIds: ['s1', 's2', 's3'],
      );
      await cache.saveEvent(
        'e1',
        _eventJson(
          'e1',
          now.add(const Duration(days: 3)),
          updatedAt: now,
          songIds: ['s1', 's2', 's3'],
        ),
        now: now,
      );
      for (final id in ['s1', 's2', 's3']) {
        await cache.saveSong(id, {'id': id, 'title': 'Música $id'}, now: now);
      }

      await _pumpRow(
        tester,
        event: event,
        prefs: prefs,
        cache: cache,
        dio: Dio(),
        now: now,
      );

      expect(find.text('Disponível sem internet · 3 músicas'), findsOneWidget);
      expect(find.byIcon(AppIcons.downloadSimple), findsOneWidget);
      expect(find.text('Guardar agora'), findsNothing);
      expect(find.text('Guardar para usar sem internet'), findsNothing);
    });

    testWidgets('parte guardada mostra botão Guardar agora, progresso e atualiza para completo',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.utc(2026, 11, 10, 12, 0);
      final cache = ReadCache(prefs);
      final event = _makeEvent(
        'e1',
        now.add(const Duration(days: 3)),
        updatedAt: now,
        songIds: ['s1', 's2', 's3'],
      );
      await cache.saveEvent(
        'e1',
        _eventJson(
          'e1',
          now.add(const Duration(days: 3)),
          updatedAt: now,
          songIds: ['s1', 's2', 's3'],
        ),
        now: now,
      );
      await cache.saveSong('s1', {'id': 's1', 'title': 'M1'}, now: now);
      await cache.saveSong('s2', {'id': 's2', 'title': 'M2'}, now: now);

      final songCompleter = Completer<void>();
      final dio = Dio();
      addTearDown(dio.close);
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) async {
            if (options.path == '/teams/t1/songs/s3') {
              await songCompleter.future;
              return handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  statusCode: 200,
                  data: {'id': 's3', 'title': 'M3', 'lyrics': 'Letra 3'},
                ),
              );
            }
            handler.reject(DioException(requestOptions: options));
          },
        ),
      );

      await _pumpRow(
        tester,
        event: event,
        prefs: prefs,
        cache: cache,
        dio: dio,
        now: now,
      );

      expect(
        find.text('Disponível sem internet · 2 de 3 músicas'),
        findsOneWidget,
      );
      expect(find.text('Guardar agora'), findsOneWidget);

      await tester.tap(find.text('Guardar agora'));
      await tester.pump();

      // Enquanto baixa: botão desabilitado com indicador de progresso.
      final button = tester.widget<TextButton>(find.byType(TextButton));
      expect(button.onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      songCompleter.complete();
      await tester.pumpAndSettle();

      // Concluído: passa para tudo guardado sem botão.
      expect(find.text('Disponível sem internet · 3 músicas'), findsOneWidget);
      expect(find.text('Guardar agora'), findsNothing);
    });

    testWidgets('nada guardado mostra Guardar para usar sem internet e avisa sem rede',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.utc(2026, 11, 10, 12, 0);
      final cache = ReadCache(prefs);
      final event = _makeEvent(
        'e1',
        now.add(const Duration(days: 3)),
        updatedAt: now,
        songIds: ['s1', 's2'],
      );

      final dio = Dio();
      addTearDown(dio.close);
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              ),
            );
          },
        ),
      );

      await _pumpRow(
        tester,
        event: event,
        prefs: prefs,
        cache: cache,
        dio: dio,
        now: now,
      );

      expect(find.text('Guardar para usar sem internet'), findsOneWidget);

      await tester.tap(find.text('Guardar para usar sem internet'));
      await tester.pumpAndSettle();

      expect(
        find.text('Conecte-se à internet para guardar esta escala.'),
        findsOneWidget,
      );
    });

    testWidgets('teto da Web mostra aviso na própria linha em vez de falhar calado',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.utc(2026, 11, 10, 12, 0);
      final webCache = ReadCache(
        prefs,
        maxCacheBytes: kMaxOfflineCacheBytes,
        maxCachedSongs: 1,
      );
      final event = _makeEvent(
        'e1',
        now.add(const Duration(days: 3)),
        updatedAt: now,
        songIds: ['s1', 's2'],
      );
      await webCache.saveEvent(
        'e1',
        _eventJson(
          'e1',
          now.add(const Duration(days: 3)),
          updatedAt: now,
          songIds: ['s1', 's2'],
        ),
        now: now,
      );
      await webCache.saveSong('s1', {'id': 's1', 'title': 'M1'}, now: now);

      await _pumpRow(
        tester,
        event: event,
        prefs: prefs,
        cache: webCache,
        dio: Dio(),
        now: now,
      );

      expect(
        find.text('Disponível sem internet · 1 de 2 músicas'),
        findsOneWidget,
      );

      await tester.tap(find.text('Guardar agora'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Limite de armazenamento do navegador atingido'),
        findsOneWidget,
      );
    });

    testWidgets('atualiza automaticamente quando offlineCacheRevisionProvider muda e esconde em escala passada',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.utc(2026, 11, 10, 12, 0);
      final cache = ReadCache(prefs);
      final futureEvent = _makeEvent(
        'e1',
        now.add(const Duration(days: 2)),
        updatedAt: now,
        songIds: ['s1'],
      );

      late WidgetRef capturedRef;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            readCacheProvider.overrideWithValue(cache),
            dioProvider.overrideWithValue(Dio()),
            offlineClockProvider.overrideWithValue(() => now),
            authControllerProvider.overrideWith(
              (ref) => _StaticAuthController(ref, const AuthState.signedOut()),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  capturedRef = ref;
                  return EventOfflineStatusRow(event: futureEvent);
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Guardar para usar sem internet'), findsOneWidget);

      await cache.saveEvent(
        'e1',
        _eventJson('e1', now.add(const Duration(days: 2)), songIds: ['s1']),
        now: now,
      );
      await cache.saveSong('s1', {'id': 's1', 'title': 'M1'}, now: now);
      capturedRef.read(offlineCacheRevisionProvider.notifier).state++;
      await tester.pump();

      expect(find.text('Disponível sem internet · 1 música'), findsOneWidget);

      // Escala passada: não renderiza nada.
      final pastEvent = _makeEvent(
        'e-past',
        now.subtract(const Duration(days: 2)),
        songIds: ['s1'],
      );
      await _pumpRow(
        tester,
        event: pastEvent,
        prefs: prefs,
        cache: cache,
        dio: Dio(),
        now: now,
      );
      expect(find.textContaining('Disponível sem internet'), findsNothing);
      expect(find.text('Guardar para usar sem internet'), findsNothing);
    });
  });
}

Future<void> _pumpRow(
  WidgetTester tester, {
  required Event event,
  required SharedPreferences prefs,
  required ReadCache cache,
  required Dio dio,
  required DateTime now,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        readCacheProvider.overrideWithValue(cache),
        dioProvider.overrideWithValue(dio),
        offlineClockProvider.overrideWithValue(() => now),
        authControllerProvider.overrideWith(
          (ref) => _StaticAuthController(ref, const AuthState.signedOut()),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: EventOfflineStatusRow(event: event),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

ProviderContainer _createContainer({
  required SharedPreferences prefs,
  required ReadCache cache,
  required Dio dio,
  required DateTime now,
}) {
  return ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      readCacheProvider.overrideWithValue(cache),
      dioProvider.overrideWithValue(dio),
      offlineClockProvider.overrideWithValue(() => now),
      authControllerProvider.overrideWith(
        (ref) => _StaticAuthController(ref, const AuthState.signedOut()),
      ),
    ],
  );
}

Event _makeEvent(
  String id,
  DateTime startsAt, {
  DateTime? updatedAt,
  List<String> songIds = const [],
}) {
  return Event.fromJson(
    _eventJson(id, startsAt, updatedAt: updatedAt, songIds: songIds),
  );
}

Map<String, dynamic> _eventJson(
  String id,
  DateTime startsAt, {
  DateTime? updatedAt,
  List<String> songIds = const [],
}) {
  return {
    'id': id,
    'teamId': 't1',
    'title': 'Culto $id',
    'startsAt': startsAt.toUtc().toIso8601String(),
    'status': 'PUBLISHED',
    'timezone': 'America/Sao_Paulo',
    if (updatedAt != null) 'updatedAt': updatedAt.toUtc().toIso8601String(),
    'assignments': const <dynamic>[],
    'services': [
      {
        'id': 'srv1',
        'label': 'Culto',
        'startsAt': startsAt.toUtc().toIso8601String(),
      },
    ],
    'songs': [
      for (final songId in songIds)
        {
          'songId': songId,
          'serviceId': 'srv1',
          'title': 'Música $songId',
        },
    ],
  };
}

class _StaticAuthController extends AuthController {
  _StaticAuthController(super.ref, this._initial);

  final AuthState _initial;

  @override
  Future<void> bootstrap() async {
    state = _initial;
  }
}
