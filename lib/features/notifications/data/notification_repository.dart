import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../domain/app_notification.dart';

class NotificationRepository {
  const NotificationRepository(this._dio);

  final Dio _dio;

  Future<List<AppNotification>> list() => _guard(() async {
        final response =
            await _dio.get<Map<String, dynamic>>('/users/me/notifications');
        return [
          for (final item in response.data!['data'] as List)
            AppNotification.fromJson(item as Map<String, dynamic>),
        ];
      });

  Future<int> unreadCount() => _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '/users/me/notifications/unread-count',
        );
        return response.data!['count'] as int;
      });

  Future<void> markAllRead() =>
      _guard(() => _dio.post<void>('/users/me/notifications/read'));

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepository(ref.watch(dioProvider)),
);

/// O número do sino. Recarrega ao voltar para o app, porque o Início fica
/// montado por dias.
final unreadNotificationsProvider = FutureProvider.autoDispose<int>((ref) {
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(lifecycle.dispose);
  return ref.watch(notificationRepositoryProvider).unreadCount();
});

/// A lista. Trazê-la já marca tudo como lido; o destaque do que era novo fica
/// até a próxima abertura.
final notificationsProvider =
    FutureProvider.autoDispose<List<AppNotification>>((ref) async {
  final repository = ref.watch(notificationRepositoryProvider);
  final items = await repository.list();
  if (items.any((item) => item.unread)) {
    try {
      await repository.markAllRead();
      ref.invalidate(unreadNotificationsProvider);
    } on ApiException {
      // A lista chegou e é o que importa: o sino continua com o número.
    }
  }
  return items;
});
