import 'dart:convert';
import 'dart:ui' show IsolateNameServer;

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../config/app_config.dart';
import '../theme/app_colors.dart';

const androidChannelId = 'escalas';
const androidChannel = AndroidNotificationChannel(
  androidChannelId,
  'Escalas',
  description: 'Publicação da escala, trocas, repertório e sugestões.',
  importance: Importance.high,
);
const presencePortName = 'pauta.presence-confirmed';
const _confirmAction = 'confirm-presence';

Future<void> showPushNotification(
  FlutterLocalNotificationsPlugin plugin,
  RemoteMessage message,
) async {
  final notification = message.notification;
  final data = message.data;
  final withAction = data['actionToken'] is String;
  if (notification == null && !withAction) return;
  await _show(
    plugin,
    id: message.messageId?.hashCode ?? message.hashCode,
    title: notification?.title ?? data['title'] as String?,
    body: notification?.body ?? data['body'] as String?,
    data: data,
    withAction: withAction,
  );
}

Future<void> _show(
  FlutterLocalNotificationsPlugin plugin, {
  required int id,
  required String? title,
  required String? body,
  required Map<String, dynamic> data,
  bool withAction = false,
}) =>
    plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          androidChannel.id,
          androidChannel.name,
          channelDescription: androidChannel.description,
          icon: 'ic_stat_pauta',
          color: AppColors.brandCobalt,
          importance: Importance.high,
          priority: Priority.high,
          onlyAlertOnce: true,
          actions: withAction
              ? const [
                  AndroidNotificationAction(
                    _confirmAction,
                    'Confirmo',
                    cancelNotification: false,
                  ),
                ]
              : null,
        ),
      ),
      payload: jsonEncode(data),
    );

/// O receiver executa este callback em outro isolate, inclusive com o app fechado.
@pragma('vm:entry-point')
Future<void> presenceNotificationResponse(NotificationResponse response) async {
  if (response.actionId != _confirmAction ||
      response.payload == null ||
      response.id == null) {
    return;
  }
  final data = jsonDecode(response.payload!) as Map<String, dynamic>;
  final token = data.remove('actionToken');
  if (token is! String) return;

  // Cliente exclusivo da ação. O interceptor de renovação da sessão pertence ao app.
  final client = Dio(
    BaseOptions(
      baseUrl: AppConfig.apiUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      followRedirects: false,
    ),
  );
  bool confirmed;
  try {
    final result = await client
        .post<void>('/notifications/confirm-presence', data: {'token': token});
    confirmed = result.statusCode == 204;
  } on DioException {
    confirmed = false;
  } finally {
    client.close();
  }
  if (confirmed) {
    IsolateNameServer.lookupPortByName(presencePortName)?.send(data['route']);
  }
  await _show(
    FlutterLocalNotificationsPlugin(),
    id: response.id!,
    title: confirmed ? 'Presença confirmada' : 'Não foi possível confirmar',
    body: confirmed ? null : 'Toque para abrir a escala.',
    data: data,
  );
}
