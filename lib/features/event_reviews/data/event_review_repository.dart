import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../domain/event_review.dart';

class EventReviewRepository {
  const EventReviewRepository(this._dio);

  final Dio _dio;

  Future<EventReviews> list(String eventId) => _guard(() async {
        final response =
            await _dio.get<Map<String, dynamic>>('/events/$eventId/reviews');
        return EventReviews.fromJson(response.data!);
      });

  Future<EventReviews> save(
    String eventId, {
    required Map<String, int> answers,
    required String text,
    required List<ReviewPerson> people,
  }) =>
      _guard(() async {
        final response = await _dio.put<Map<String, dynamic>>(
          '/events/$eventId/reviews/mine',
          data: {
            'answers': [
              for (final e in answers.entries) {'key': e.key, 'score': e.value},
            ],
            'text': text,
            'people': [
              for (final p in people)
                {
                  'membershipId': p.membershipId,
                  'score': p.score,
                  'note': p.note,
                },
            ],
          },
        );
        return EventReviews.fromJson(response.data!);
      });

  Future<List<PendingReview>> pending(String teamId) => _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '/teams/$teamId/event-reviews/pending',
        );
        return [
          for (final item in response.data!['items'] as List)
            PendingReview.fromJson(item as Map<String, dynamic>),
        ];
      });

  Future<void> delete(String eventId) => _guard(
        () => _dio.delete<void>('/events/$eventId/reviews/mine'),
      );

  Future<MemberReviewSummary> memberSummary(
    String teamId,
    String membershipId,
  ) =>
      _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '/teams/$teamId/members/$membershipId/reviews',
        );
        return MemberReviewSummary.fromJson(response.data!);
      });

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final eventReviewRepositoryProvider = Provider<EventReviewRepository>(
  (ref) => EventReviewRepository(ref.watch(dioProvider)),
);

/// As escalas que esperam a minha avaliação. Só quem lidera pede: a rota
/// responde 403 a quem não lidera.
final pendingReviewsProvider =
    FutureProvider.autoDispose.family<List<PendingReview>, String>(
  (ref, teamId) => ref.watch(eventReviewRepositoryProvider).pending(teamId),
);

final eventReviewsProvider =
    FutureProvider.autoDispose.family<EventReviews, String>(
  (ref, eventId) => ref.watch(eventReviewRepositoryProvider).list(eventId),
);

final memberReviewSummaryProvider = FutureProvider.autoDispose
    .family<MemberReviewSummary, ({String teamId, String membershipId})>(
  (ref, key) => ref
      .watch(eventReviewRepositoryProvider)
      .memberSummary(key.teamId, key.membershipId),
);
