import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/features/event_reviews/domain/event_review.dart';

void main() {
  test('lê a avaliação e separa a minha das outras', () {
    final data = EventReviews.fromJson({
      'questions': [
        {'key': 'flow', 'text': 'O louvor fluiu?'},
      ],
      'canReview': true,
      'reviews': [
        {
          'mine': false,
          'authorName': 'Ana',
          'answers': {'flow': 4, 'sound': null},
          'text': null,
          'people': [
            {'membershipId': 'm1', 'name': 'Maria', 'score': null, 'note': 'Ok'},
          ],
        },
        {'mine': true, 'authorName': 'Samuel', 'answers': {'flow': 5}},
      ],
    });
    expect(data.mine?.answers, {'flow': 5});
    expect(data.others.single.answers, {'flow': 4});
    expect(data.others.single.people.single.score, isNull);
  });
}
