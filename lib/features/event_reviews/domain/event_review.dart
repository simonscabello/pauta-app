/// A avaliação de uma escala pela liderança. Só quem liderava quando ela foi
/// escrita lê (a regra é do servidor; ver docs/produto/avaliacoes.md).
class ReviewQuestion {
  const ReviewQuestion({required this.key, required this.text});

  factory ReviewQuestion.fromJson(Map<String, dynamic> json) => ReviewQuestion(
        key: json['key'] as String,
        text: json['text'] as String,
      );

  final String key;
  final String text;
}

class ReviewPerson {
  const ReviewPerson({
    required this.membershipId,
    required this.name,
    this.score,
    this.note,
  });

  factory ReviewPerson.fromJson(Map<String, dynamic> json) => ReviewPerson(
        membershipId: json['membershipId'] as String,
        name: json['name'] as String? ?? '',
        score: json['score'] as int?,
        note: json['note'] as String?,
      );

  final String membershipId;
  final String name;
  final int? score;
  final String? note;
}

class EventReview {
  const EventReview({
    required this.mine,
    required this.authorName,
    required this.answers,
    required this.text,
    required this.people,
  });

  factory EventReview.fromJson(Map<String, dynamic> json) => EventReview(
        mine: json['mine'] as bool? ?? false,
        authorName: json['authorName'] as String? ?? '',
        answers: {
          for (final entry
              in (json['answers'] as Map<String, dynamic>? ?? const {}).entries)
            if (entry.value is int) entry.key: entry.value as int,
        },
        text: json['text'] as String?,
        people: [
          for (final p in json['people'] as List<dynamic>? ?? const [])
            ReviewPerson.fromJson(p as Map<String, dynamic>),
        ],
      );

  final bool mine;
  final String authorName;
  final Map<String, int> answers;
  final String? text;
  final List<ReviewPerson> people;
}

class EventReviews {
  const EventReviews({
    required this.questions,
    required this.canReview,
    required this.reviews,
  });

  factory EventReviews.fromJson(Map<String, dynamic> json) => EventReviews(
        questions: [
          for (final q in json['questions'] as List<dynamic>? ?? const [])
            ReviewQuestion.fromJson(q as Map<String, dynamic>),
        ],
        canReview: json['canReview'] as bool? ?? false,
        reviews: [
          for (final r in json['reviews'] as List<dynamic>? ?? const [])
            EventReview.fromJson(r as Map<String, dynamic>),
        ],
      );

  final List<ReviewQuestion> questions;
  final bool canReview;
  final List<EventReview> reviews;

  EventReview? get mine => reviews.where((r) => r.mine).firstOrNull;
  List<EventReview> get others => reviews.where((r) => !r.mine).toList();
}

class MemberReviewEntry {
  const MemberReviewEntry({
    required this.eventId,
    required this.startsAt,
    required this.authorName,
    this.score,
    this.note,
  });

  factory MemberReviewEntry.fromJson(Map<String, dynamic> json) =>
      MemberReviewEntry(
        eventId: json['eventId'] as String,
        startsAt: DateTime.parse(json['startsAt'] as String).toLocal(),
        authorName: json['authorName'] as String? ?? '',
        score: json['score'] as int?,
        note: json['note'] as String?,
      );

  final String eventId;
  final DateTime startsAt;
  final String authorName;
  final int? score;
  final String? note;
}

class MemberReviewSummary {
  const MemberReviewSummary({
    required this.average,
    required this.count,
    required this.entries,
  });

  factory MemberReviewSummary.fromJson(Map<String, dynamic> json) =>
      MemberReviewSummary(
        average: (json['average'] as num?)?.toDouble(),
        count: json['count'] as int? ?? 0,
        entries: [
          for (final e in json['entries'] as List<dynamic>? ?? const [])
            MemberReviewEntry.fromJson(e as Map<String, dynamic>),
        ],
      );

  final double? average;
  final int count;
  final List<MemberReviewEntry> entries;
}

/// Uma escala que já passou e ainda espera a avaliação de quem pede
/// (`GET /teams/:id/event-reviews/pending`: publicada, dos últimos 14 dias,
/// no máximo três). É o lembrete do Início e a faixa no topo da escala.
class PendingReview {
  const PendingReview({
    required this.eventId,
    required this.startsAt,
    this.title,
  });

  factory PendingReview.fromJson(Map<String, dynamic> json) => PendingReview(
        eventId: json['eventId'] as String,
        startsAt: DateTime.parse(json['startsAt'] as String),
        title: json['title'] as String?,
      );

  final String eventId;
  final DateTime startsAt;
  final String? title;
}
