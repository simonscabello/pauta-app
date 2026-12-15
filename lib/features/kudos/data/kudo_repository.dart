import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../domain/kudo.dart';

class KudoRepository {
  const KudoRepository(this._dio);

  final Dio _dio;

  Future<EventKudos> forEvent(String eventId) => _guard(() async {
        final response =
            await _dio.get<Map<String, dynamic>>('/events/$eventId/kudos');
        return EventKudos.fromJson(response.data!);
      });

  Future<void> send(String eventId, String recipientId, String text) => _guard(
        () => _dio.post<void>(
          '/events/$eventId/kudos',
          data: {'recipientMembershipId': recipientId, 'text': text},
        ),
      );

  Future<void> congratulate(String teamId, String membershipId, String text) =>
      _guard(
        () => _dio.post<void>(
          '/teams/$teamId/members/$membershipId/birthday-kudos',
          data: {'text': text},
        ),
      );

  Future<List<Kudo>> received(String teamId) => _guard(() async {
        final response = await _dio
            .get<Map<String, dynamic>>('/teams/$teamId/kudos/received');
        return kudoList(response.data!);
      });

  Future<List<Kudo>> birthdaysToday(String teamId) => _guard(() async {
        final response = await _dio
            .get<Map<String, dynamic>>('/teams/$teamId/kudos/birthdays');
        return kudoList(response.data!);
      });

  Future<void> delete(String teamId, String kudoId) =>
      _guard(() => _dio.delete<void>('/teams/$teamId/kudos/$kudoId'));

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final kudoRepositoryProvider = Provider<KudoRepository>(
  (ref) => KudoRepository(ref.watch(dioProvider)),
);

final eventKudosProvider =
    FutureProvider.autoDispose.family<EventKudos, String>(
  (ref, eventId) => ref.watch(kudoRepositoryProvider).forEvent(eventId),
);

/// O que eu recebi nos últimos 30 dias (Início e /inicio/elogios).
final receivedKudosProvider =
    FutureProvider.autoDispose.family<List<Kudo>, String>(
  (ref, teamId) => ref.watch(kudoRepositoryProvider).received(teamId),
);

/// Os parabéns de quem faz aniversário hoje (folha de Aniversários).
final birthdayKudosProvider =
    FutureProvider.autoDispose.family<List<Kudo>, String>(
  (ref, teamId) => ref.watch(kudoRepositoryProvider).birthdaysToday(teamId),
);
