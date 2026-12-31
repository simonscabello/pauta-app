import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../platform/web_bridge.dart';
import 'presence_notification.dart';

/// O que o backend manda em `data`: para onde ir e de que equipe e o assunto.
class PushTap {
  const PushTap({required this.route, required this.teamId, required this.kind});

  final String route;
  final String teamId;
  final String kind;

  static PushTap? fromData(Map<String, dynamic> data) {
    final route = data['route'];
    final teamId = data['teamId'];
    if (route is! String || route.isEmpty) return null;
    return PushTap(
      route: route,
      teamId: teamId is String ? teamId : '',
      kind: data['kind'] is String ? data['kind'] as String : '',
    );
  }
}

/// Com 'notification' o Android já desenha o aviso em segundo plano.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  if (message.notification == null) {
    await showPushNotification(FlutterLocalNotificationsPlugin(), message);
  }
}

/// O aparelho: permissao, canal, token e o toque que chega.
///
/// **Nao navega e nao conhece a arvore de rotas.** Quem leva o toque ate a
/// tela e o [PushCoordinator]; separar os dois deixa esta classe testavel e
/// mantem a decisao de "trocar de equipe antes de navegar" num lugar so.
///
/// Tudo aqui **degrada em silencio**: sem `google-services.json`, sem Google
/// Play Services ou na Web, o app continua inteiro -- so nao avisa.
///
/// Plano: docs/superpowers/plans/2026-09-08-notificacoes.md
class PushService {
  PushService(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<PushTap>.broadcast();

  FirebaseMessaging? _messaging;
  bool _ready = false;

  /// A chave publica do Web Push, que o servidor entrega. Sem ela o
  /// navegador nao assina, e o aviso na Web fica desligado.
  String? _webPushKey;

  /// Android e iPhone (FCM) e navegador com service worker e Push API (Web Push). No
  /// iPhone, so com o Pauta adicionado a tela de inicio -- ver
  /// [needsInstallForPush]. O desktop nativo nao tem para onde entregar.
  static bool get isSupported =>
      _isAndroid ||
      (AppConfig.isIosApp && AppConfig.firebaseIosAppId.isNotEmpty) ||
      (kIsWeb && WebBridge.pushSupported);

  /// iPhone no Safari, fora da tela de inicio: o aviso existe, mas so depois
  /// de instalar. A tela explica em vez de esconder o assunto.
  static bool get needsInstallForPush => kIsWeb && WebBridge.pushNeedsInstall;

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// O aviso chega pelo navegador, e nao por um app instalado: muda o nome
  /// que a tela da ao aparelho ("neste navegador") e onde se desbloqueia.
  static bool get isBrowser => kIsWeb;

  /// A resposta do navegador ao pedido de aviso: `granted`, `denied`,
  /// `default` (ainda não perguntado) ou `unsupported`.
  static String get browserPermission =>
      kIsWeb ? WebBridge.pushPermission : 'unsupported';

  /// Como o servidor chama este tipo de aparelho. O app da Play tem nome
  /// próprio para não receber o aviso de baixar o APK novo.
  String get platform => kIsWeb
      ? 'web'
      : AppConfig.isIosApp
          ? 'ios'
          : AppConfig.isPlayStore
              ? 'android-play'
              : 'android';

  /// Na Web, o pedido de permissao precisa nascer de um toque (o Safari
  /// recusa o que nao nasce). A tela oferece um botao em vez de perguntar
  /// sozinha.
  static bool get permissionNeedsGesture => kIsWeb;

  /// Recebe a chave publica do servidor. `null` desliga o aviso no navegador.
  void setWebPushKey(String? key) {
    _webPushKey = key == null || key.isEmpty ? null : key;
  }

  bool get hasWebPushKey => _webPushKey != null;

  bool get isReady => _ready;

  /// Toques em avisos, venham do Android ou da notificacao que o proprio app
  /// desenhou enquanto estava aberto.
  Stream<PushTap> get onTap => _taps.stream;

  final _confirmed = StreamController<String>.broadcast();
  Stream<String> get onPresenceConfirmed => _confirmed.stream;
  ReceivePort? _presencePort;

  final _received = StreamController<void>.broadcast();

  /// Chegou um aviso com o app aberto.
  Stream<void> get onReceived => _received.stream;

  /// Prepara o SDK e o canal. Chamado uma vez, no boot.
  ///
  /// **Nao pede permissao** -- ver [requestPermission].
  Future<void> init() async {
    if (!isSupported || _ready) return;
    if (kIsWeb) {
      WebBridge.onPushTap(_addTapJson);
      _ready = true;
      return;
    }
    try {
      if (AppConfig.isIosApp) {
        await _initIos();
        return;
      }
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);

      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_pauta'),
        ),
        onDidReceiveBackgroundNotificationResponse: presenceNotificationResponse,
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload == null || payload.isEmpty) return;
          final tap = PushTap.fromData(
            jsonDecode(payload) as Map<String, dynamic>,
          );
          if (tap != null) _taps.add(tap);
        },
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(androidChannel);

      final port = _presencePort = ReceivePort();
      IsolateNameServer.removePortNameMapping(presencePortName);
      IsolateNameServer.registerPortWithName(port.sendPort, presencePortName);
      port.listen((route) {
        if (route is String) _confirmed.add(route);
      });

      _messaging = FirebaseMessaging.instance;

      // Com o app aberto o FCM **nao desenha nada**. Sem esta linha o aviso
      // some justamente para quem esta com o app na mao -- o caso mais facil
      // de testar e o mais facil de dar como quebrado.
      FirebaseMessaging.onMessage.listen((message) {
        _received.add(null);
        unawaited(showPushNotification(_plugin, message));
      });

      _listenToTaps();
      _ready = true;
    } catch (error) {
      debugPrint('Push indisponivel: $error');
    }
  }

  /// No iPhone quem desenha o aviso é sempre o sistema, também com o app
  /// aberto. O botão Confirmo fica no Android e no Chrome: aqui o toque abre a
  /// escala.
  Future<void> _initIos() async {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: AppConfig.firebaseIosApiKey,
        appId: AppConfig.firebaseIosAppId,
        messagingSenderId: '926357997565',
        projectId: 'pauta-app-1f31b',
        iosBundleId: 'br.com.pautalouvor.app',
      ),
    );
    final messaging = _messaging = FirebaseMessaging.instance;
    // É isto que pede o token à Apple: na abertura o plugin tenta sozinho, mas
    // antes de o Firebase existir, e desiste.
    await messaging.setAutoInitEnabled(true);
    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      sound: true,
    );
    FirebaseMessaging.onMessage.listen((_) => _received.add(null));
    _listenToTaps();
    _ready = true;
  }

  void _listenToTaps() {
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final tap = PushTap.fromData(message.data);
      if (tap != null) _taps.add(tap);
    });
  }

  /// O aviso que abriu o app quando ele estava fechado.
  Future<PushTap?> initialTap() async {
    if (kIsWeb) {
      final json = WebBridge.takeInitialPushTap();
      return json == null ? null : _tapFromJson(json);
    }
    if (!AppConfig.isIosApp) {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final payload = launch?.notificationResponse?.payload;
      if (launch?.didNotificationLaunchApp == true && payload != null) {
        final tap = _tapFromJson(payload);
        if (tap != null) return tap;
      }
    }
    final message = await _messaging?.getInitialMessage();
    if (message == null) return null;
    return PushTap.fromData(message.data);
  }

  /// Pede a permissao do Android 13+ e do iPhone.
  ///
  /// **Chamada depois de a pessoa ver a primeira escala**, e nao no primeiro
  /// boot: quem ainda nao sabe o que o app faz nao tem como decidir se quer
  /// ser avisado, e um "nao" dado ali e caro -- o sistema so volta a
  /// perguntar uma vez.
  Future<bool> requestPermission() async {
    if (kIsWeb) {
      return await WebBridge.requestPushPermission() == 'granted';
    }
    final messaging = _messaging;
    if (messaging == null) return false;
    try {
      final settings = await messaging.requestPermission();
      return _granted(settings);
    } catch (error) {
      debugPrint('Falha ao pedir permissao de notificacao: $error');
      return false;
    }
  }

  Future<bool> hasPermission() async {
    if (kIsWeb) return WebBridge.pushPermission == 'granted';
    final messaging = _messaging;
    if (messaging == null) return false;
    try {
      return _granted(await messaging.getNotificationSettings());
    } catch (_) {
      return false;
    }
  }

  /// O token deste aparelho, ou nulo quando nao ha push.
  ///
  /// No Android o token existe mesmo sem a permissao concedida -- ela controla
  /// a **exibicao**, nao a entrega. Por isso o registro no servidor acontece
  /// ao entrar na conta, e nao depois de pedir permissao.
  Future<String?> currentToken() async {
    if (kIsWeb) {
      final key = _webPushKey;
      if (key == null) return WebBridge.pushCurrentSubscription();
      return WebBridge.pushSubscribe(key);
    }
    final messaging = _messaging;
    if (messaging == null) return null;
    try {
      // No iPhone o FCM só dá o token depois do da Apple, que chega pela rede
      // logo após a abertura. Se demorar mais, o [PushCoordinator] tenta
      // de novo quando o app volta à frente.
      if (AppConfig.isIosApp) {
        for (var i = 0; i < 10 && await messaging.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
      return await messaging.getToken();
    } catch (error) {
      debugPrint('Falha ao obter o token do aparelho: $error');
      return null;
    }
  }

  /// O FCM troca o token sozinho (reinstalacao, restauracao de backup, limpeza
  /// de dados). Sem escutar isto, o aparelho para de receber em silencio.
  Stream<String> get onTokenRefresh =>
      _messaging?.onTokenRefresh ?? const Stream<String>.empty();

  /// O navegador bloqueou o aviso (a pessoa negou, ou desligou nas
  /// configuracoes do site). So a propria pessoa desfaz, pelo navegador.
  bool get isBlockedByBrowser => kIsWeb && WebBridge.pushPermission == 'denied';

  void _addTapJson(String json) {
    final data = _decodePayload(json);
    if (data == null) return;
    final confirmedRoute = data['confirmedRoute'];
    if (confirmedRoute is String) {
      _confirmed.add(confirmedRoute);
      return;
    }
    final tap = PushTap.fromData(data);
    if (tap != null) _taps.add(tap);
  }

  static PushTap? _tapFromJson(String json) {
    final data = _decodePayload(json);
    return data == null ? null : PushTap.fromData(data);
  }

  static Map<String, dynamic>? _decodePayload(String json) {
    try {
      final data = jsonDecode(json);
      return data is Map<String, dynamic> ? data : null;
    } catch (_) {
      return null;
    }
  }

  static bool _granted(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
      settings.authorizationStatus == AuthorizationStatus.provisional;

  void dispose() {
    if (_presencePort != null) {
      IsolateNameServer.removePortNameMapping(presencePortName);
      _presencePort!.close();
    }
    _confirmed.close();
  }
}

final pushServiceProvider = Provider<PushService>((ref) {
  final service = PushService(FlutterLocalNotificationsPlugin());
  ref.onDispose(service.dispose);
  return service;
});
