import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/features/team/domain/team_models.dart';

// As regras da escala como a API as devolve: o texto da linha e o tipo que
// este app ainda não conhece, que some em vez de quebrar a lista.
void main() {
  test('lê dupla e limite, com o texto da linha', () {
    final rules = ScheduleRule.listFromJson([
      {
        'id': 'r1',
        'kind': 'APART',
        'membershipId': 'k',
        'name': 'Kelly',
        'otherMembershipId': 'm',
        'otherName': 'Marli',
        'maxPerMonth': null,
      },
      {
        'id': 'r2',
        'kind': 'MAX_PER_MONTH',
        'membershipId': 'b',
        'name': 'Bia',
        'otherMembershipId': null,
        'otherName': null,
        'maxPerMonth': 1,
      },
      {'id': 'r3', 'kind': 'SOMETHING_NEW', 'membershipId': 'x', 'name': 'X'},
    ]);

    expect(rules.map((r) => r.people), ['Kelly e Marli', 'Bia']);
    expect(rules.map((r) => r.description), [
      'Nunca na mesma escala',
      'No máximo 1 escala no mês',
    ]);
  });
}
