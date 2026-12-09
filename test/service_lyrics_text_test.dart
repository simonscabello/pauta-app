import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/features/events/domain/service_lyrics_text.dart';

void main() {
  test('mantém a ordem e separa títulos, letras e músicas', () {
    final text = buildServiceLyricsText([
      (title: 'Primeira', lyrics: 'Verso 1\nVerso 2'),
      (title: 'Sem letra', lyrics: '  '),
      (title: 'Última', lyrics: 'Refrão'),
    ]);

    expect(
      text,
      'Primeira\n\nVerso 1\nVerso 2\n\n---\n\n'
      'Sem letra\n(sem letra no Pauta)\n\n---\n\n'
      'Última\n\nRefrão',
    );
  });

  test('retorna nulo quando nenhuma música tem letra', () {
    expect(
      buildServiceLyricsText([
        (title: 'Primeira', lyrics: null),
        (title: 'Segunda', lyrics: ' \n '),
      ]),
      isNull,
    );
  });
}
