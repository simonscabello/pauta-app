import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';

/// O link de calendário da pessoa (`/users/me/calendar-feed`): as escalas
/// dela num `.ics` que o Google Agenda ou o iPhone assinam e atualizam
/// sozinhos.
class CalendarFeedRepository {
  const CalendarFeedRepository(this._dio);

  final Dio _dio;

  Future<({bool active, DateTime? createdAt})> status() {
    return _guard(() async {
      final response =
          await _dio.get<Map<String, dynamic>>('/users/me/calendar-feed');
      final data = response.data!;
      final createdAt = data['createdAt'] as String?;
      return (
        active: data['active'] as bool? ?? false,
        createdAt: createdAt == null ? null : DateTime.parse(createdAt),
      );
    });
  }

  /// Cria o link (e desliga o anterior). O servidor guarda só o hash: o
  /// endereço aparece aqui uma vez.
  Future<String> create() {
    return _guard(() async {
      final response =
          await _dio.post<Map<String, dynamic>>('/users/me/calendar-feed');
      return calendarFeedUrl(response.data!['token'] as String);
    });
  }

  Future<void> revoke() {
    return _guard(() => _dio.delete<void>('/users/me/calendar-feed'));
  }

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

/// Fora do `/api/v1`, como o servidor serve: o calendário busca sem login.
String calendarFeedUrl(String token) =>
    '${AppConfig.apiBaseUrl}/calendario/$token.ics';

final calendarFeedRepositoryProvider = Provider<CalendarFeedRepository>(
  (ref) => CalendarFeedRepository(ref.watch(dioProvider)),
);

final calendarFeedStatusProvider =
    FutureProvider.autoDispose<({bool active, DateTime? createdAt})>(
  (ref) => ref.watch(calendarFeedRepositoryProvider).status(),
);
