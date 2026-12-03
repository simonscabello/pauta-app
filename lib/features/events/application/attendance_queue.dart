import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/storage/read_cache.dart';
import '../../auth/application/auth_controller.dart';
import '../data/agenda_provider.dart';
import '../data/event_repository.dart';
import '../domain/event_models.dart';

enum AttendanceKind { service, rehearsal }

typedef AttendanceKey = (String eventId, AttendanceKind kind);

class AttendanceEntry {
  const AttendanceEntry.pending(bool this.answer, {this.sending = false})
      : error = null;
  const AttendanceEntry.rejected(String this.error)
      : answer = null,
        sending = false;

  final bool? answer;
  final String? error;
  final bool sending;
}

typedef AttendanceEntries = Map<AttendanceKey, AttendanceEntry>;

final attendanceQueueProvider =
    StateNotifierProvider<AttendanceQueue, AttendanceEntries>((ref) {
  final userId = ref.watch(
    authControllerProvider.select(
      (auth) => auth.status == AuthStatus.authenticated ? auth.user?.id : null,
    ),
  );
  return AttendanceQueue(ref, userId);
});

class AttendanceQueue extends StateNotifier<AttendanceEntries> {
  AttendanceQueue(this._ref, this._userId)
      : _cache = _userId == null ? null : _ref.read(readCacheProvider),
        super({}) {
    _epoch = _cache?.sessionEpoch;
    if (_userId == null) return;
    final entries = _cache!.readAttendance(_userId);
    for (final kind in AttendanceKind.values) {
      final prefix = '${kind.name}.';
      for (final item in entries.entries) {
        if (!item.key.startsWith(prefix)) continue;
        final key = (item.key.substring(prefix.length), kind);
        final value = item.value;
        if (value is bool) state[key] = AttendanceEntry.pending(value);
        if (value is String) state[key] = AttendanceEntry.rejected(value);
      }
    }
    _scheduleRetry();
  }

  final Ref _ref;
  final String? _userId;
  final ReadCache? _cache;
  late final int? _epoch;
  Future<void> _tail = Future.value();
  Future<void>? _flushing;
  Timer? _retry;

  bool _current() {
    final epoch = _epoch;
    if (!mounted || epoch == null || !_cache!.isSessionCurrent(epoch)) {
      return false;
    }
    final auth = _ref.read(authControllerProvider);
    return auth.status == AuthStatus.authenticated && auth.user?.id == _userId;
  }

  // Envios manuais, reenvios e desfazer passam na mesma ordem pelo aparelho.
  Future<void> _run(Future<void> Function() operation) {
    if (!_current()) return Future.value();
    final next = _tail.then((_) async {
      if (_current()) await operation();
    });
    _tail = next.catchError((_) {});
    return next;
  }

  Future<void> submit(AttendanceKey key, bool answer) =>
      _run(() => _send(key, answer));

  Future<void> discard(AttendanceKey key) => _run(() async {
        if (state.containsKey(key)) await _save(key, null);
      });

  Future<void> _save(
    AttendanceKey key,
    AttendanceEntry? entry,
  ) async {
    final next = {...state}..remove(key);
    if (entry != null) next[key] = entry;
    try {
      await _cache!.saveAttendance(
        _userId!,
        {
          for (final item in next.entries)
            '${item.key.$2.name}.${item.key.$1}':
                item.value.answer ?? item.value.error!,
        },
        _epoch!,
      );
    } catch (_) {
      throw const ApiException(
        'Não foi possível salvar a resposta no aparelho.',
      );
    }
    if (_current()) {
      state = next;
      _scheduleRetry();
    }
  }

  Future<void> _send(AttendanceKey key, bool answer) async {
    final previous = state[key];
    if (previous?.answer case final pending?) {
      state = {...state, key: AttendanceEntry.pending(pending, sending: true)};
    }
    try {
      final repo = _ref.read(eventRepositoryProvider);
      late final Event event;
      try {
        event = key.$2 == AttendanceKind.service
            ? await repo.respond(
                key.$1,
                confirmed: answer,
                sessionCurrent: _current,
              )
            : await repo.answerRehearsal(
                key.$1,
                attending: answer,
                sessionCurrent: _current,
              );
      } on ApiException catch (error) {
        if (!_current()) return;
        final status = error.statusCode;
        // Limite de requisições (429) também é passageiro: a resposta
        // continua na fila, e o `flush` para por aqui.
        if (status == null || status == 429 || status >= 500) {
          if (previous?.answer != answer) {
            await _save(key, AttendanceEntry.pending(answer));
          }
        } else {
          await _save(key, AttendanceEntry.rejected(error.message));
        }
        return;
      }
      if (!_current()) return;
      if (previous != null) await _save(key, null);
      if (!_current()) return;
      _ref.invalidate(eventProvider(key.$1));
      invalidateAgendaLists(_ref.invalidate, event.teamId);
    } finally {
      if (_current() && state[key]?.sending == true) {
        state = {...state, key: previous!};
      }
    }
  }

  Future<void> flush() {
    if (!mounted || !state.values.any((entry) => entry.answer != null)) {
      return Future.value();
    }
    return _flushing ??= _flushPending().whenComplete(() => _flushing = null);
  }

  Future<void> _flushPending() async {
    for (final key in state.keys.toList()) {
      if (!_current()) return;
      try {
        await _run(() async {
          final answer = state[key]?.answer;
          if (answer != null) await _send(key, answer);
        });
      } on ApiException {
        // O registro anterior continua no aparelho se a gravação falhou.
        return;
      }
      if (!_current() || state[key]?.answer != null) return;
    }
  }

  void _scheduleRetry() {
    if (state.values.any((entry) => entry.answer != null)) {
      // Também cobre voltar a ter sinal sem sair da tela nem atualizar a agenda.
      _retry ??=
          Timer.periodic(const Duration(minutes: 1), (_) => unawaited(flush()));
    } else {
      _retry?.cancel();
      _retry = null;
    }
  }

  @override
  void dispose() {
    _retry?.cancel();
    super.dispose();
  }
}
