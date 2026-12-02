import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../domain/whatsapp_link.dart';

/// Vínculo individual da conta com os avisos pelo WhatsApp (`/users/me/whatsapp`).
class WhatsAppRepository {
  const WhatsAppRepository(this._dio);

  final Dio _dio;

  Future<WhatsAppLink> status() {
    return _guard(() async {
      final response =
          await _dio.get<Map<String, dynamic>>('/users/me/whatsapp');
      return WhatsAppLink.fromJson(response.data!);
    });
  }

  /// Gera um código novo (invalida o anterior; vale 30 min) e devolve o
  /// estado atualizado com `linkCode` preenchido.
  Future<WhatsAppLink> createLinkCode() {
    return _guard(() async {
      final response =
          await _dio.post<Map<String, dynamic>>('/users/me/whatsapp/link-code');
      return WhatsAppLink.fromJson(response.data!);
    });
  }

  /// Desliga os avisos e apaga o número vinculado.
  Future<void> unlink() {
    return _guard(() => _dio.delete<void>('/users/me/whatsapp'));
  }

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final whatsAppRepositoryProvider = Provider<WhatsAppRepository>((ref) {
  return WhatsAppRepository(ref.watch(dioProvider));
});

/// O estado dos avisos pelo WhatsApp da pessoa. `autoDispose` para não segurar
/// estado velho entre visitas ao Perfil.
final whatsAppLinkProvider = FutureProvider.autoDispose<WhatsAppLink>((ref) {
  return ref.watch(whatsAppRepositoryProvider).status();
});

/// Relógio da tela, fixável nos testes para conferir vencimento do código.
final whatsAppClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// Abertura de endereço externo (`wa.me`), substituível nos testes.
final whatsAppUrlLauncherProvider = Provider<Future<bool> Function(Uri)>(
  (ref) => (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);
