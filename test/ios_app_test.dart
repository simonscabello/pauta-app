import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/config/app_config.dart';
import 'package:louvor_app/features/auth/data/auth_repository.dart';
import 'package:louvor_app/features/help/domain/help_faq.dart';

void main() {
  test('só o iPhone conta como app de loja sem o build da Play', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(AppConfig.updatesByStore, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(AppConfig.updatesByStore, isFalse);
  });

  // Declarar o botão faria a API mandar só `data`, que o iPhone não mostra.
  test('o iPhone se registra sem declarar o botão Confirmo', () async {
    final queries = <String, Map<String, dynamic>>{};
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            queries[(options.data as Map)['platform'] as String] =
                options.queryParameters;
            handler.resolve(Response(requestOptions: options, statusCode: 204));
          },
        ),
      );
    final repository = AuthRepository(dio);
    await repository.registerDevice(token: 't', platform: 'ios');
    await repository.registerDevice(token: 't', platform: 'android');
    expect(queries['ios'], isEmpty);
    expect(queries['android'], {'presenceActions': '1'});
  });

  // Regra 2.3.10 da App Store.
  test('a Ajuda não cita o Android', () {
    for (final entry in [...helpFaq, ...leaderHelpFaq]) {
      expect('${entry.question} ${entry.answer}', isNot(contains('Android')));
    }
  });
}
