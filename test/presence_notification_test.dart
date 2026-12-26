import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/push/presence_notification.dart';
import 'package:louvor_app/core/push/push_service.dart';

/// O cliente da ação só consegue se conectar ao servidor local deste teste.
class LocalApi extends HttpOverrides {
  LocalApi(this.port);
  final int port;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.findProxy = (_) => 'DIRECT';
    client.connectionFactory = (url, host, proxyPort) =>
        Socket.startConnect(InternetAddress.loopbackIPv4, port);
    return client;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  const data = {
    'route': '/agenda/abc',
    'teamId': 'equipe',
    'kind': 'PRESENCE_REMINDER',
    'title': 'Você confirma presença?',
    'actionToken': 'credencial-de-teste',
  };
  final plugin = FlutterLocalNotificationsPlugin();
  final shown = <Map<dynamic, dynamic>>[];

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    shown.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'show') shown.add(call.arguments as Map);
      if (call.method == 'getNotificationAppLaunchDetails') {
        return {
          'notificationLaunchedApp': true,
          'notificationResponse': {
            'notificationId': 42,
            'notificationResponseType': 0,
            'payload': jsonEncode(data),
          },
        };
      }
      return null;
    });
  });

  test('desenha data em segundo plano, sem duplicar o aviso do FCM', () async {
    await firebaseBackgroundHandler(const RemoteMessage(data: data));
    const legacy =
        RemoteMessage(notification: RemoteNotification(title: 'Repertório'));
    await firebaseBackgroundHandler(legacy);
    final details = shown.single['platformSpecifics'];
    expect(details['channelId'], androidChannelId);
    expect(details['icon'], 'ic_stat_pauta');
    final action = details['actions'].single;
    expect(action['title'], 'Confirmo');
    expect(action['showsUserInterface'], false);
    await showPushNotification(plugin, legacy);
    expect(shown.last['title'], 'Repertório');
    expect(shown.last['platformSpecifics']['actions'], anyOf(isNull, isEmpty));
  });

  test('toque no aviso local com app fechado recupera a escala e a equipe',
      () async {
    final tap = await PushService(plugin).initialTap();
    expect(tap?.route, data['route']);
    expect(tap?.teamId, data['teamId']);
  });

  for (final status in [204, 409]) {
    test('ação recebe HTTP $status e substitui o aviso no mesmo id', () async {
      final api = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => api.close(force: true));
      final request = api.first.then((request) async {
        final body = await utf8.decoder.bind(request).join();
        request.response.statusCode = status;
        await request.response.close();
        return (
          request.method,
          request.uri.path,
          request.headers.value('authorization'),
          jsonDecode(body)
        );
      });
      final port = ReceivePort();
      IsolateNameServer.registerPortWithName(port.sendPort, presencePortName);
      addTearDown(() {
        IsolateNameServer.removePortNameMapping(presencePortName);
        port.close();
      });
      await HttpOverrides.runWithHttpOverrides(
        () => presenceNotificationResponse(
          NotificationResponse(
            notificationResponseType:
                NotificationResponseType.selectedNotificationAction,
            id: 42,
            actionId: 'confirm-presence',
            payload: jsonEncode(data),
          ),
        ),
        LocalApi(api.port),
      );
      final (method, path, authorization, body) = await request;
      expect(method, 'POST');
      expect(path, '/api/v1/notifications/confirm-presence');
      expect(authorization, isNull);
      expect(body, {'token': data['actionToken']});
      expect(shown.single['id'], 42);
      expect(jsonDecode(shown.single['payload'])['actionToken'], isNull);
      expect(jsonDecode(shown.single['payload'])['route'], data['route']);
      if (status == 204) {
        expect(shown.single['title'], 'Presença confirmada');
        expect(await port.first, data['route']);
      } else {
        expect(shown.single['title'], 'Não foi possível confirmar');
        expect(shown.single['body'], 'Toque para abrir a escala.');
      }
    });
  }
}
