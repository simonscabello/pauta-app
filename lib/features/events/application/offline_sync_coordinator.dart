import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/date/civil_date.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/offline_policy.dart';
import '../../../core/storage/read_cache.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_models.dart';
import '../../songs/data/song_repository.dart';
import '../data/event_repository.dart';
import '../domain/event_models.dart';
import 'attendance_queue.dart';

/// Relógio injetável do pré-carregamento offline, para testes determinísticos.
final offlineClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Incrementado sempre que escalas ou músicas entram ou saem do cache local,
/// para telas como o Perfil atualizarem a contagem sem polling.
final offlineCacheRevisionProvider = StateProvider<int>((ref) => 0);

/// Quantas escalas e músicas estão guardadas neste aparelho agora.
final offlineCacheSummaryProvider = Provider<OfflineCacheSummary>((ref) {
  ref.watch(offlineCacheRevisionProvider);
  try {
    return ref.watch(readCacheProvider).summary();
  } catch (_) {
    return const OfflineCacheSummary(scheduleCount: 0, songCount: 0);
  }
});

/// Chave estrutural para consultar a disponibilidade offline de uma escala.
class EventOfflineQuery {
  EventOfflineQuery({
    required this.eventId,
    required Iterable<String> songIds,
  }) : songIds = (songIds.toSet().toList()..sort());

  final String eventId;
  final List<String> songIds;

  @override
  bool operator ==(Object other) {
    if (other is! EventOfflineQuery ||
        other.eventId != eventId ||
        other.songIds.length != songIds.length) {
      return false;
    }
    for (var i = 0; i < songIds.length; i++) {
      if (other.songIds[i] != songIds[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(eventId, Object.hashAll(songIds));
}

/// Estado de disponibilidade sem internet de uma escala específica.
/// Reage automaticamente a qualquer alteração no cache local.
final eventOfflineStatusProvider = Provider.autoDispose
    .family<EventOfflineStatus, EventOfflineQuery>((ref, query) {
  ref.watch(offlineCacheRevisionProvider);
  try {
    return ref
        .watch(readCacheProvider)
        .eventOfflineStatus(query.eventId, query.songIds);
  } catch (_) {
    return EventOfflineStatus(
      eventCached: false,
      savedSongs: 0,
      totalSongs: query.songIds.length,
    );
  }
});

/// Resultado de guardar uma escala específica sob demanda para uso sem rede.
enum EventOfflineSaveOutcome {
  /// A escala e todas as músicas dela ficaram guardadas no aparelho.
  completed,

  /// O teto de armazenamento da Web (150 músicas ou ~2 MB) impediu guardar
  /// tudo o que faltava.
  webLimitReached,

  /// A passada atingiu o teto de requisições ([kMaxOfflineRequestsPerPass]);
  /// o que coube foi salvo e é possível continuar tocando novamente.
  requestBudgetReached,

  /// O servidor respondeu 429 (limite de requisições por minuto).
  rateLimited,

  /// Sem internet ou falha ao falar com o servidor.
  networkFailed,

  /// Erro 4xx do servidor (escala apagada ou sem permissão).
  clientError,

  /// A conta saiu ou mudou durante a operação.
  sessionInvalidated,
}

class EventOfflineSaveResult {
  const EventOfflineSaveResult({
    required this.outcome,
    required this.status,
    this.errorMessage,
  });

  final EventOfflineSaveOutcome outcome;
  final EventOfflineStatus status;
  final String? errorMessage;
}

/// Mantém as escalas e cifras do modo culto prontas no aparelho.
///
/// - Ao abrir ou retomar o app com rede (no máximo uma vez a cada 6 h),
///   verifica as equipes do usuário e atualiza o que mudou.
/// - Quando a lista `upcoming` chega fresca da rede (Home/Agenda), reage de
///   imediato a escalas novas ou editadas (`updatedAt`), sem esperar as 6 h.
/// - Só baixa texto (JSON da escala + letra/cifra das músicas), nunca áudio.
/// - Limita cada passada a [kMaxOfflineRequestsPerPass] GETs (20) e renova
///   músicas já guardadas a cada 24 h (abrir com rede e editar renovam na hora).
/// - Respeita o orçamento de bytes na Web antes de baixar (escala mais próxima
///   primeiro) e roda a limpeza completa no máximo uma vez por dia, apenas na
///   sincronização agendada.
class OfflineSyncCoordinator with WidgetsBindingObserver {
  OfflineSyncCoordinator(
    this._ref, {
    int maxRequestsPerPass = kMaxOfflineRequestsPerPass,
  }) : _maxRequestsPerPass = maxRequestsPerPass {
    _attachLifecycle();
    _ref.listen<AuthState>(
      authControllerProvider,
      (previous, next) {
        final readyNow =
            next.status == AuthStatus.authenticated && next.teams.isNotEmpty;
        final wasReady = previous?.status == AuthStatus.authenticated &&
            (previous?.teams.isNotEmpty ?? false);
        final wasSignedIn = previous?.status == AuthStatus.authenticated;
        final signedOutNow = next.status != AuthStatus.authenticated;
        final userChanged = previous?.user?.id != null &&
            previous?.user?.id != next.user?.id;

        if ((!readyNow && wasReady) ||
            (wasSignedIn && signedOutNow) ||
            userChanged) {
          _invalidateSession();
          notifyCacheChanged();
        }
        if (readyNow && (!wasReady || userChanged)) {
          unawaited(syncIfDue());
        } else if (next.status == AuthStatus.authenticated &&
            (!wasSignedIn || userChanged)) {
          unawaited(flushAttendance());
        }
      },
      fireImmediately: true,
    );
  }

  final Ref _ref;
  final int _maxRequestsPerPass;
  bool _lifecycleAttached = false;
  bool _disposed = false;
  int _localSession = 0;
  Future<void>? _syncAllInFlight;
  final Map<String, Future<_SyncPassOutcome>> _inFlightTeams = {};
  final Map<String, Future<EventOfflineSaveResult>> _inFlightEvents = {};
  final Set<String> _syncedTeamsInWindow = {};
  DateTime? _windowStartedAt;

  void _attachLifecycle() {
    try {
      WidgetsBinding.instance.addObserver(this);
      _lifecycleAttached = true;
    } catch (_) {
      // Em testes unitários puros sem WidgetsBinding, o coordenador ainda
      // funciona pelas chamadas diretas.
    }
  }

  void dispose() {
    _disposed = true;
    _localSession++;
    _syncAllInFlight = null;
    _inFlightTeams.clear();
    _inFlightEvents.clear();
    if (_lifecycleAttached) {
      WidgetsBinding.instance.removeObserver(this);
      _lifecycleAttached = false;
    }
  }

  void _invalidateSession() {
    _localSession++;
    _readCacheOrNull()?.bumpSession();
    _ref.invalidate(attendanceQueueProvider);
    _syncAllInFlight = null;
    _inFlightTeams.clear();
    _inFlightEvents.clear();
    _syncedTeamsInWindow.clear();
    _windowStartedAt = null;
  }

  bool _isSessionActive(
    int expectedCacheSession,
    int expectedLocalSession,
    ReadCache cache,
  ) {
    return !_disposed &&
        _localSession == expectedLocalSession &&
        cache.isSessionCurrent(expectedCacheSession);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(syncIfDue());
    }
  }

  ReadCache? _readCacheOrNull() {
    try {
      return _ref.read(readCacheProvider);
    } catch (_) {
      return null;
    }
  }

  void notifyCacheChanged() {
    if (_disposed) return;
    try {
      _ref.read(offlineCacheRevisionProvider.notifier).state++;
    } catch (_) {}
  }

  Future<void> flushAttendance() async {
    if (_disposed) return;
    await _ref.read(attendanceQueueProvider.notifier).flush();
  }

  /// Sincroniza todas as equipes da conta quando já se passaram ao menos 6 h
  /// desde a última sincronização (ou sempre, com [force]).
  Future<void> syncIfDue({bool force = false}) {
    if (_disposed) return Future.value();
    final running = _syncAllInFlight;
    if (running != null) return running;
    final future = _runSyncIfDue(force: force);
    _syncAllInFlight = future;
    return future.whenComplete(() {
      if (identical(_syncAllInFlight, future)) {
        _syncAllInFlight = null;
      }
    });
  }

  Future<void> _runSyncIfDue({required bool force}) async {
    if (_disposed) return;
    final auth = _ref.read(authControllerProvider);
    if (auth.status != AuthStatus.authenticated) return;

    final cache = _readCacheOrNull();
    if (cache == null) return;

    final cacheSession = cache.sessionEpoch;
    final localSession = _localSession;
    await flushAttendance();
    if (!_isSessionActive(cacheSession, localSession, cache) ||
        auth.teams.isEmpty) {
      return;
    }
    final now = _ref.read(offlineClockProvider)().toUtc();
    if (!force &&
        !shouldRunScheduledSync(
          lastSyncAt: cache.readLastSyncAt(),
          now: now,
        )) {
      return;
    }

    // Limpeza completa roda no máximo uma vez por dia (e só na sincronização
    // agendada, nunca a cada reconstrução do `upcoming` na Home). Rodar antes
    // libera espaço de escalas expiradas para o orçamento de bytes da Web.
    final prunePlan = await cache.pruneIfDue(
      now: now,
      expectedSession: cacheSession,
    );
    if (!_isSessionActive(cacheSession, localSession, cache)) return;
    if (prunePlan != null && !prunePlan.isEmpty) {
      notifyCacheChanged();
    }

    final eventRepo = _ref.read(eventRepositoryProvider);
    final budget = _SyncRequestBudget(_maxRequestsPerPass);
    var anyOnline = false;
    var rateLimited = false;

    for (final team in auth.teams) {
      if (!_isSessionActive(cacheSession, localSession, cache)) return;
      if (budget.isExhausted) break;

      final inFlight = _inFlightTeams[team.teamId];
      if (inFlight != null) {
        final outcome = await inFlight;
        if (!_isSessionActive(cacheSession, localSession, cache)) return;
        if (outcome == _SyncPassOutcome.rateLimited) {
          rateLimited = true;
          break;
        }
        continue;
      }

      if (!budget.tryConsume()) break;
      try {
        final list = await eventRepo.list(team.teamId, scope: 'upcoming');
        if (!_isSessionActive(cacheSession, localSession, cache)) return;
        if (list.fromCache) {
          // Sem conexão agora: tenta de novo na próxima abertura.
          break;
        }
        anyOnline = true;
        final outcome = await _syncTeamLocked(
          team: team,
          upcomingEvents: list.data,
          now: now,
          budget: budget,
          cacheSession: cacheSession,
          localSession: localSession,
        );
        if (outcome == _SyncPassOutcome.sessionInvalidated) return;
        if (outcome == _SyncPassOutcome.rateLimited) {
          rateLimited = true;
          break;
        }
        if (outcome == _SyncPassOutcome.networkFailed ||
            outcome == _SyncPassOutcome.budgetReached) {
          break;
        }
      } on ApiException catch (e) {
        if (!_isSessionActive(cacheSession, localSession, cache)) return;
        final status = e.statusCode;
        if (status == 429) {
          rateLimited = true;
          break;
        }
        if (status != null && status >= 400 && status < 500) {
          // 404/403 numa equipe: pula e tenta a próxima.
          continue;
        }
        break;
      } catch (_) {
        // Falha de rede ou sessão: o modo offline nunca derruba a navegação.
        break;
      }
    }

    if (anyOnline &&
        !rateLimited &&
        _isSessionActive(cacheSession, localSession, cache)) {
      await cache.saveLastSyncAt(now, expectedSession: cacheSession);
    }
  }

  /// Pré-carrega a partir de uma listagem `upcoming` recém-chegada da rede.
  ///
  /// Escalas cujo `updatedAt` mudou são renovadas na hora; escalas inalteradas
  /// não refazem `GET /events/:id`; músicas só são buscadas quando ainda não
  /// estão no aparelho ou quando passaram de 24 h.
  Future<void> syncFromUpcoming({
    required TeamSummary team,
    required List<Event> upcomingEvents,
    DateTime? now,
  }) async {
    if (_disposed) return;
    final cache = _readCacheOrNull();
    if (cache == null) return;

    final cacheSession = cache.sessionEpoch;
    final localSession = _localSession;
    await flushAttendance();
    if (!_isSessionActive(cacheSession, localSession, cache)) return;
    await _syncTeamLocked(
      team: team,
      upcomingEvents: upcomingEvents,
      now: now,
      budget: _SyncRequestBudget(_maxRequestsPerPass),
      cacheSession: cacheSession,
      localSession: localSession,
    );
  }

  Future<_SyncPassOutcome> _syncTeamLocked({
    required TeamSummary team,
    required List<Event> upcomingEvents,
    DateTime? now,
    required _SyncRequestBudget budget,
    required int cacheSession,
    required int localSession,
  }) async {
    if (_disposed) return _SyncPassOutcome.sessionInvalidated;
    final existing = _inFlightTeams[team.teamId];
    if (existing != null) {
      return existing;
    }

    final future = _runSyncFromUpcoming(
      team: team,
      upcomingEvents: upcomingEvents,
      now: now,
      budget: budget,
      cacheSession: cacheSession,
      localSession: localSession,
    );
    _inFlightTeams[team.teamId] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightTeams[team.teamId], future)) {
        _inFlightTeams.remove(team.teamId);
      }
    }
  }

  /// Guarda na hora uma escala específica e as músicas que faltam no aparelho,
  /// respeitando o mesmo orçamento de requisições (uma de cada vez) e o mesmo
  /// teto da Web (150 músicas e ~2 MB conferidos antes de baixar).
  Future<EventOfflineSaveResult> saveEventNow(
    Event event, {
    DateTime? now,
  }) async {
    final songIds = event.songs.map((song) => song.songId).toList();
    if (_disposed) {
      return EventOfflineSaveResult(
        outcome: EventOfflineSaveOutcome.sessionInvalidated,
        status: EventOfflineStatus(
          eventCached: false,
          savedSongs: 0,
          totalSongs: songIds.toSet().length,
        ),
      );
    }

    final existing = _inFlightEvents[event.id];
    if (existing != null) return existing;

    final future = _runSaveEventNow(event, now: now);
    _inFlightEvents[event.id] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightEvents[event.id], future)) {
        _inFlightEvents.remove(event.id);
      }
    }
  }

  Future<EventOfflineSaveResult> _runSaveEventNow(
    Event event, {
    DateTime? now,
  }) async {
    final songIds = event.songs.map((song) => song.songId).toList();
    final cache = _readCacheOrNull();
    if (cache == null) {
      return EventOfflineSaveResult(
        outcome: EventOfflineSaveOutcome.networkFailed,
        status: EventOfflineStatus(
          eventCached: false,
          savedSongs: 0,
          totalSongs: songIds.toSet().length,
        ),
      );
    }

    final cacheSession = cache.sessionEpoch;
    final localSession = _localSession;
    final clock = (now ?? _ref.read(offlineClockProvider)()).toUtc();
    final eventRepo = _ref.read(eventRepositoryProvider);
    final songRepo = _ref.read(songRepositoryProvider);
    final budget = _SyncRequestBudget(_maxRequestsPerPass);
    final webBudget = _WebCacheBudget(cache);

    final result = await _syncSingleEvent(
      item: event,
      clock: clock,
      cache: cache,
      eventRepo: eventRepo,
      songRepo: songRepo,
      budget: budget,
      webBudget: webBudget,
      cacheSession: cacheSession,
      localSession: localSession,
      prioritizeMissingSongs: true,
      requireAllKnownSongsInCache: true,
    );

    if (result.sessionInvalidated ||
        !_isSessionActive(cacheSession, localSession, cache)) {
      return EventOfflineSaveResult(
        outcome: EventOfflineSaveOutcome.sessionInvalidated,
        status: cache.eventOfflineStatus(event.id, songIds),
      );
    }

    if (result.cacheChanged) {
      notifyCacheChanged();
    }

    final status = cache.eventOfflineStatus(event.id, songIds);
    final EventOfflineSaveOutcome outcome;
    if (result.rateLimited) {
      outcome = EventOfflineSaveOutcome.rateLimited;
    } else if (result.networkFailed) {
      outcome = EventOfflineSaveOutcome.networkFailed;
    } else if (result.clientError) {
      outcome = EventOfflineSaveOutcome.clientError;
    } else if (result.webLimitReached) {
      outcome = EventOfflineSaveOutcome.webLimitReached;
    } else if (result.requestBudgetReached) {
      outcome = EventOfflineSaveOutcome.requestBudgetReached;
    } else {
      outcome = EventOfflineSaveOutcome.completed;
    }

    return EventOfflineSaveResult(
      outcome: outcome,
      status: status,
      errorMessage: result.errorMessage,
    );
  }

  Future<_SyncPassOutcome> _runSyncFromUpcoming({
    required TeamSummary team,
    required List<Event> upcomingEvents,
    DateTime? now,
    required _SyncRequestBudget budget,
    required int cacheSession,
    required int localSession,
  }) async {
    final cache = _readCacheOrNull();
    if (cache == null ||
        !_isSessionActive(cacheSession, localSession, cache)) {
      return _SyncPassOutcome.sessionInvalidated;
    }

    final clock = (now ?? _ref.read(offlineClockProvider)()).toUtc();
    final eventRepo = _ref.read(eventRepositoryProvider);
    final songRepo = _ref.read(songRepositoryProvider);
    final webBudget = _WebCacheBudget(cache);

    var candidates = upcomingEvents;
    // A consulta padrão da Home traz 20 itens. Em equipes que escalam por
    // culto (3–4 por domingo), 20 itens podem não cobrir os 30 dias ou o
    // mês seguinte — aí completamos com `listRange` (limite 100), sem gravar
    // o recorte no cache e ignorando resposta vinda do cache.
    if (upcomingEvents.length >= 20) {
      final tzName = upcomingEvents.first.timezone.isEmpty
          ? 'America/Sao_Paulo'
          : upcomingEvents.first.timezone;
      final today = _civilDate(clock, tzName);
      final windowEnd = offlinePrefetchWindowEnd(
        todayCivil: today,
        canManage: team.canManage,
      );
      final lastDay = _civilDate(upcomingEvents.last.startsAt.toUtc(), tzName);
      if (lastDay.isBefore(windowEnd) &&
          !budget.isExhausted &&
          !webBudget.isByteBudgetExceeded) {
        if (budget.tryConsume()) {
          try {
            final range = await eventRepo.listRange(
              team.teamId,
              from: dateKey(today),
              to: dateKey(windowEnd),
              cache: false,
            );
            if (!_isSessionActive(cacheSession, localSession, cache)) {
              return _SyncPassOutcome.sessionInvalidated;
            }
            if (!range.fromCache) {
              candidates = range.data;
            }
          } on ApiException catch (e) {
            if (!_isSessionActive(cacheSession, localSession, cache)) {
              return _SyncPassOutcome.sessionInvalidated;
            }
            if (e.statusCode == 429) {
              return _SyncPassOutcome.rateLimited;
            }
            // Outros erros: segue com os 20 que já vieram.
          } catch (_) {
            if (!_isSessionActive(cacheSession, localSession, cache)) {
              return _SyncPassOutcome.sessionInvalidated;
            }
            // Segue com os 20 que já vieram.
          }
        }
      }
    }

    final selected = selectEventsForOfflinePrefetch(
      candidates,
      membershipId: team.membershipId,
      canManage: team.canManage,
      now: clock,
    );

    var cacheChanged = false;
    var rateLimited = false;
    var networkFailed = false;
    var stoppedEarly = false;

    for (final item in selected) {
      final step = await _syncSingleEvent(
        item: item,
        clock: clock,
        cache: cache,
        eventRepo: eventRepo,
        songRepo: songRepo,
        budget: budget,
        webBudget: webBudget,
        cacheSession: cacheSession,
        localSession: localSession,
      );
      if (step.cacheChanged) {
        cacheChanged = true;
      }
      if (step.sessionInvalidated) {
        return _SyncPassOutcome.sessionInvalidated;
      }
      if (step.rateLimited) {
        rateLimited = true;
        break;
      }
      if (step.networkFailed) {
        networkFailed = true;
        break;
      }
      if (step.clientError) {
        // 404/403 (escala apagada ou despublicada no meio): pula e segue.
        continue;
      }
      if (step.webLimitReached || step.requestBudgetReached) {
        stoppedEarly = true;
        break;
      }
    }

    if (!_isSessionActive(cacheSession, localSession, cache)) {
      return _SyncPassOutcome.sessionInvalidated;
    }

    if (cacheChanged) {
      notifyCacheChanged();
    }

    if (rateLimited) return _SyncPassOutcome.rateLimited;
    if (networkFailed) return _SyncPassOutcome.networkFailed;
    if (!stoppedEarly) {
      await _recordTeamSynced(
        team.teamId,
        clock,
        cache,
        cacheSession: cacheSession,
        localSession: localSession,
      );
    }
    return stoppedEarly
        ? _SyncPassOutcome.budgetReached
        : _SyncPassOutcome.completed;
  }

  /// Sincroniza uma escala e o detalhe de suas músicas (letra e cifra) sob um
  /// orçamento de requisições e um controle de teto da Web compartilhados.
  Future<_SingleEventSyncResult> _syncSingleEvent({
    required Event item,
    required DateTime clock,
    required ReadCache cache,
    required EventRepository eventRepo,
    required SongRepository songRepo,
    required _SyncRequestBudget budget,
    required _WebCacheBudget webBudget,
    required int cacheSession,
    required int localSession,
    bool prioritizeMissingSongs = false,
    bool requireAllKnownSongsInCache = false,
  }) async {
    if (!_isSessionActive(cacheSession, localSession, cache)) {
      return const _SingleEventSyncResult(sessionInvalidated: true);
    }

    final cached = cache.readEvent(item.id);
    final cachedUpdatedAt = cache.readEventUpdatedAt(item.id);
    var refreshEvent = needsOfflineRefresh(
      cachedAt: cached?.cachedAt,
      cachedUpdatedAt: cachedUpdatedAt,
      remoteUpdatedAt: item.updatedAt,
      now: clock,
    );

    Event? cachedEvent;
    if (!refreshEvent && cached != null) {
      cachedEvent = Event.fromJson(cached.data);
      if (requireAllKnownSongsInCache && item.songs.isNotEmpty) {
        final cachedSongIds = cachedEvent.songs.map((s) => s.songId).toSet();
        if (item.songs.any((s) => !cachedSongIds.contains(s.songId))) {
          refreshEvent = true;
        }
      }
    }

    var cacheChanged = false;
    Event fullEvent;
    if (refreshEvent) {
      if (webBudget.checkByteLimitExceeded()) {
        return const _SingleEventSyncResult(webLimitReached: true);
      }
      if (!budget.tryConsume()) {
        return const _SingleEventSyncResult(requestBudgetReached: true);
      }
      final beforeBytes =
          webBudget.hasByteCap ? cache.eventByteSize(item.id) : 0;
      try {
        final fetched = await eventRepo.find(item.id);
        if (!_isSessionActive(cacheSession, localSession, cache)) {
          return const _SingleEventSyncResult(sessionInvalidated: true);
        }
        if (fetched.fromCache) {
          return const _SingleEventSyncResult(networkFailed: true);
        }
        fullEvent = fetched.data;
        cacheChanged = true;
        if (webBudget.hasByteCap) {
          final afterBytes = cache.eventByteSize(item.id);
          webBudget.recordBytesDelta(afterBytes - beforeBytes);
        }
      } on ApiException catch (e) {
        if (!_isSessionActive(cacheSession, localSession, cache)) {
          return const _SingleEventSyncResult(sessionInvalidated: true);
        }
        final status = e.statusCode;
        if (status == 429) {
          return const _SingleEventSyncResult(rateLimited: true);
        }
        if (status != null && status >= 400 && status < 500) {
          return _SingleEventSyncResult(
            clientError: true,
            errorMessage: e.message,
          );
        }
        return const _SingleEventSyncResult(networkFailed: true);
      } catch (_) {
        return const _SingleEventSyncResult(networkFailed: true);
      }
    } else {
      fullEvent = cachedEvent!;
    }

    if (fullEvent.songs.isNotEmpty) {
      final rawSongIds = fullEvent.songs.map((song) => song.songId).toList();
      final orderedSongIds = prioritizeMissingSongs
          ? [
              for (final id in rawSongIds)
                if (cache.readSongEntry(id) == null) id,
              for (final id in rawSongIds)
                if (cache.readSongEntry(id) != null) id,
            ]
          : rawSongIds;

      final songResult = await songRepo.prefetch(
        fullEvent.teamId,
        orderedSongIds,
        now: clock,
        maxRequests: budget.remaining,
        expectedSession: cacheSession,
        shouldContinue: () {
          if (!_isSessionActive(cacheSession, localSession, cache)) {
            return false;
          }
          return !webBudget.checkByteLimitExceeded();
        },
        canStoreNewSong: () => !webBudget.checkSongCapExceededForNewSong(),
        onSongSaved: webBudget.hasByteCap
            ? (deltaBytes) => webBudget.recordBytesDelta(deltaBytes)
            : null,
        onNewSongSaved:
            webBudget.hasSongCap ? () => webBudget.recordNewSongSaved() : null,
      );
      budget.consumeCount(songResult.requestsMade);
      if (songResult.savedCount > 0) {
        cacheChanged = true;
      }
      if (!_isSessionActive(cacheSession, localSession, cache)) {
        return _SingleEventSyncResult(
          cacheChanged: cacheChanged,
          sessionInvalidated: true,
        );
      }
      if (songResult.rateLimited) {
        return _SingleEventSyncResult(
          cacheChanged: cacheChanged,
          rateLimited: true,
        );
      }
      if (songResult.networkFailed) {
        return _SingleEventSyncResult(
          cacheChanged: cacheChanged,
          networkFailed: true,
        );
      }
      if (webBudget.hitLimit) {
        return _SingleEventSyncResult(
          cacheChanged: cacheChanged,
          webLimitReached: true,
        );
      }
      if (songResult.stopped) {
        return _SingleEventSyncResult(
          cacheChanged: cacheChanged,
          requestBudgetReached: true,
        );
      }
    }

    return _SingleEventSyncResult(cacheChanged: cacheChanged);
  }

  Future<void> _recordTeamSynced(
    String teamId,
    DateTime now,
    ReadCache cache, {
    required int cacheSession,
    required int localSession,
  }) async {
    if (!_isSessionActive(cacheSession, localSession, cache)) return;
    if (_windowStartedAt == null ||
        now.difference(_windowStartedAt!) >= kOfflineRefreshInterval) {
      _windowStartedAt = now;
      _syncedTeamsInWindow.clear();
    }
    _syncedTeamsInWindow.add(teamId);

    final teams = _ref.read(authControllerProvider).teams;
    if (teams.isNotEmpty &&
        teams.every((t) => _syncedTeamsInWindow.contains(t.teamId))) {
      await cache.saveLastSyncAt(now, expectedSession: cacheSession);
    }
  }

  static DateTime _civilDate(DateTime utc, String timezone) {
    try {
      final local = tz.TZDateTime.from(utc, tz.getLocation(timezone));
      return DateTime.utc(local.year, local.month, local.day);
    } catch (_) {
      return DateTime.utc(utc.year, utc.month, utc.day);
    }
  }
}

enum _SyncPassOutcome {
  completed,
  budgetReached,
  rateLimited,
  networkFailed,
  sessionInvalidated,
}

class _SyncRequestBudget {
  _SyncRequestBudget(int maxRequests) : _remaining = maxRequests;

  int _remaining;

  int get remaining => _remaining;
  bool get isExhausted => _remaining <= 0;

  bool tryConsume() {
    if (_remaining <= 0) return false;
    _remaining--;
    return true;
  }

  void consumeCount(int count) {
    _remaining -= count;
    if (_remaining < 0) _remaining = 0;
  }
}

class _WebCacheBudget {
  _WebCacheBudget(this._cache);

  final ReadCache _cache;
  int? _currentBytes;
  int? _currentSongs;
  bool _hitLimit = false;

  bool get hasByteCap => _cache.maxCacheBytes != null;
  bool get hasSongCap => _cache.maxCachedSongs != null;
  bool get hitLimit => _hitLimit;

  bool get isByteBudgetExceeded {
    final cap = _cache.maxCacheBytes;
    if (cap == null) return false;
    _currentBytes ??= _cache.offlineBytes();
    return _currentBytes! >= cap;
  }

  bool checkByteLimitExceeded() {
    if (isByteBudgetExceeded) {
      _hitLimit = true;
      return true;
    }
    return false;
  }

  bool checkSongCapExceededForNewSong() {
    final cap = _cache.maxCachedSongs;
    if (cap == null) return false;
    _currentSongs ??= _cache.summary().songCount;
    if (_currentSongs! >= cap) {
      _hitLimit = true;
      return true;
    }
    return false;
  }

  void recordBytesDelta(int deltaBytes) {
    if (_currentBytes != null) {
      _currentBytes = _currentBytes! + deltaBytes;
    }
  }

  void recordNewSongSaved() {
    if (_currentSongs != null) {
      _currentSongs = _currentSongs! + 1;
    }
  }
}

class _SingleEventSyncResult {
  const _SingleEventSyncResult({
    this.cacheChanged = false,
    this.sessionInvalidated = false,
    this.rateLimited = false,
    this.networkFailed = false,
    this.clientError = false,
    this.webLimitReached = false,
    this.requestBudgetReached = false,
    this.errorMessage,
  });

  final bool cacheChanged;
  final bool sessionInvalidated;
  final bool rateLimited;
  final bool networkFailed;
  final bool clientError;
  final bool webLimitReached;
  final bool requestBudgetReached;
  final String? errorMessage;
}

/// Observado pelo widget raiz ([LouvorApp]) para viver durante toda a sessão.
final offlineSyncCoordinatorProvider = Provider<OfflineSyncCoordinator>((ref) {
  final coordinator = OfflineSyncCoordinator(ref);
  ref.onDispose(coordinator.dispose);
  return coordinator;
});
