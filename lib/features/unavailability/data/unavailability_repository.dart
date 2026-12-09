import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../home/domain/availability_shortcut.dart';
import '../domain/unavailability_models.dart';

class UnavailabilityRepository {
  const UnavailabilityRepository(this._dio);

  final Dio _dio;

  Future<List<Unavailability>> listMine(String teamId) {
    return _guard(() async {
      final response = await _dio.get<List<dynamic>>(
        '/teams/$teamId/unavailabilities/me',
      );
      return response.data!
          .map((e) => Unavailability.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  /// O mês que vem de quem pergunta: os dias que avisou e os que já têm
  /// escala publicada.
  Future<AvailabilityMonth> myNextMonth(String teamId) {
    return _guard(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/teams/$teamId/unavailabilities/me/month',
      );
      return availabilityMonthFromJson(response.data!);
    });
  }

  /// "Posso todos os dias" do mês (ou desfazer). Devolve o mês atualizado.
  Future<AvailabilityMonth> setMonthAnswer(
    String teamId, {
    required DateTime month,
    required bool allFree,
  }) {
    return _guard(() async {
      final response = await _dio.put<Map<String, dynamic>>(
        '/teams/$teamId/unavailabilities/me/month',
        data: {'month': _toMonthKey(month), 'allFree': allFree},
      );
      return availabilityMonthFromJson(response.data!);
    });
  }

  /// Quem já respondeu sobre o mês (só quem lidera). `answer` é `DAYS`,
  /// `ALL_FREE` ou nulo.
  Future<List<MonthAnswer>> monthAnswers(String teamId, DateTime month) {
    return _guard(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/teams/$teamId/unavailabilities/answers',
        queryParameters: {'month': _toMonthKey(month)},
      );
      return [
        for (final m in response.data!['members'] as List<dynamic>)
          (
            membershipId: (m as Map<String, dynamic>)['membershipId'] as String,
            displayName: m['displayName'] as String,
            answer: m['answer'] as String?,
          ),
      ];
    });
  }

  /// A equipe inteira num intervalo de dias. É o que alimenta o calendário do
  /// líder: ele precisa ver o mês antes de montar as escalas, e não descobrir
  /// a ausência ao abrir a escala de um domingo específico.
  Future<List<Unavailability>> listTeam(
    String teamId, {
    required DateTime from,
    required DateTime to,
  }) {
    return _guard(() async {
      final response = await _dio.get<List<dynamic>>(
        '/teams/$teamId/unavailabilities',
        queryParameters: {'from': _toDateKey(from), 'to': _toDateKey(to)},
      );
      return response.data!
          .map((e) => Unavailability.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<List<Unavailability>> add(
    String teamId, {
    required List<DateTime> dates,
    String? reason,
    String? membershipId,
  }) {
    return _guard(() async {
      final response = await _dio.post<List<dynamic>>(
        '/teams/$teamId/unavailabilities',
        data: {
          'dates': dates.map(_toDateKey).toList(),
          if (reason != null && reason.isNotEmpty) 'reason': reason,
          if (membershipId != null) 'membershipId': membershipId,
        },
      );
      return response.data!
          .map((e) => Unavailability.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  /// Trocar o motivo de **um** dia.
  ///
  /// O `add` grava um motivo para o lote inteiro e o servidor ignora os dias
  /// que já existiam, então remarcar nunca corrigia o texto. Vazio apaga o
  /// motivo, e o dia continua marcado.
  Future<Unavailability> updateReason(
    String teamId,
    String id, {
    required String? reason,
  }) {
    return _guard(() async {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/teams/$teamId/unavailabilities/$id',
        data: {'reason': (reason?.isEmpty ?? true) ? null : reason},
      );
      return Unavailability.fromJson(response.data!);
    });
  }

  Future<void> remove(String teamId, String id) {
    return _guard(() async {
      await _dio.delete<void>('/teams/$teamId/unavailabilities/$id');
    });
  }

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

String _toMonthKey(DateTime month) =>
    '${month.year}-${month.month.toString().padLeft(2, '0')}';

/// Quem da equipe respondeu sobre o mês (`GET .../unavailabilities/answers`).
typedef MonthAnswer = ({String membershipId, String displayName, String? answer});

String _toDateKey(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

final unavailabilityRepositoryProvider =
    Provider<UnavailabilityRepository>((ref) {
  return UnavailabilityRepository(ref.watch(dioProvider));
});

final myUnavailabilityProvider =
    FutureProvider.autoDispose.family<List<Unavailability>, String>(
  (ref, teamId) =>
      ref.watch(unavailabilityRepositoryProvider).listMine(teamId),
);

final myAvailabilityMonthProvider =
    FutureProvider.autoDispose.family<AvailabilityMonth, String>(
  (ref, teamId) =>
      ref.watch(unavailabilityRepositoryProvider).myNextMonth(teamId),
);

/// Quem já respondeu sobre o mês, para o "Quem não pode" de quem lidera.
final teamMonthAnswersProvider =
    FutureProvider.autoDispose.family<List<MonthAnswer>, TeamMonth>(
  (ref, m) => ref
      .watch(unavailabilityRepositoryProvider)
      .monthAnswers(m.teamId, DateTime(m.year, m.month)),
);

/// Um mês civil de uma equipe. A chave é o mês, e não um intervalo livre:
/// o calendário anda de mês em mês, e assim voltar ao mês anterior reaproveita
/// o que já foi carregado.
typedef TeamMonth = ({String teamId, int year, int month});

final teamUnavailabilityProvider =
    FutureProvider.autoDispose.family<List<Unavailability>, TeamMonth>(
  (ref, month) => ref.watch(unavailabilityRepositoryProvider).listTeam(
        month.teamId,
        from: DateTime(month.year, month.month, 1),
        // Dia zero do mês seguinte é o último dia deste — sem tabela de 28,
        // 30, 31 e fevereiro bissexto.
        to: DateTime(month.year, month.month + 1, 0),
      ),
);
