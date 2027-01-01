import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/events/domain/setlist_blocks.dart';

/// As músicas da escala separadas por momento, e o que acontece ao mover.
void main() {
  EventSong song(String title, [String? moment]) => EventSong(
        songId: title,
        serviceId: 's',
        title: title,
        moment: moment == null ? null : 'OUTRO',
        momentLabel: moment,
      );
  const avisos = EventServiceItem(serviceId: 's', label: 'Avisos');

  List<String> nomes(List<ServiceEntry> order) => [
        for (final row in setlistRows(order))
          switch (row) {
            MomentRow(:final title) => '[$title]',
            EntryRow(entry: final EventSong s) => s.title,
            EntryRow(entry: final EventServiceItem i) => i.label,
          },
      ];

  final ordem = <ServiceEntry>[
    song('A', 'Abertura'),
    song('B', 'Louvor'),
    song('C', 'Louvor'),
    song('D', 'Ceia'),
  ];

  test('um título por momento; sem momento nenhum, lista sem título', () {
    expect(nomes(ordem), ['[Abertura]', 'A', '[Louvor]', 'B', 'C', '[Ceia]', 'D']);
    expect(nomes([song('A'), avisos, song('B')]), ['A', 'Avisos', 'B']);
    expect(
      nomes([song('A', 'Louvor'), avisos, song('B', 'Louvor'), song('C')]),
      ['[Louvor]', 'A', 'Avisos', '[Louvor]', 'B', '[Sem momento]', 'C'],
    );
  });

  test('arrastar dentro do momento só troca a ordem', () {
    expect(
      nomes(moveSetlistEntry(ordem, 4, 3)),
      ['[Abertura]', 'A', '[Louvor]', 'C', 'B', '[Ceia]', 'D'],
    );
  });

  test('a música solta embaixo de outro momento passa a ser dele', () {
    // C para logo abaixo do título da Ceia.
    final depois = moveSetlistEntry(ordem, 4, 5);
    expect(
      nomes(depois),
      ['[Abertura]', 'A', '[Louvor]', 'B', '[Ceia]', 'C', 'D'],
    );
    expect((depois[2] as EventSong).momentLabel, 'Ceia');
  });

  test('o aviso solto no meio do louvor não muda o momento de ninguém', () {
    final depois = moveSetlistEntry([...ordem, avisos], 7, 4);
    expect(
      nomes(depois),
      [
        '[Abertura]', 'A', '[Louvor]', 'B', 'Avisos', '[Louvor]', 'C',
        '[Ceia]', 'D',
      ],
    );
  });

  test('o momento se move inteiro, e encontra o outro trecho dele', () {
    expect(
      nomes(moveSetlistBlock(ordem, 1, 2)),
      ['[Abertura]', 'A', '[Ceia]', 'D', '[Louvor]', 'B', 'C'],
    );
    expect(
      nomes(
        moveSetlistBlock(
          [song('A', 'Louvor'), avisos, song('B', 'Louvor')],
          1,
          2,
        ),
      ),
      ['[Louvor]', 'A', 'B', 'Avisos'],
    );
  });

  test('a música nova entra no fim do momento dela', () {
    final lista = [...ordem];
    addToSetlist(lista, song('N', 'Louvor'));
    addToSetlist(lista, song('M'));
    expect(
      nomes(lista),
      [
        '[Abertura]', 'A', '[Louvor]', 'B', 'C', 'N', '[Ceia]', 'D',
        '[Sem momento]', 'M',
      ],
    );
  });
}
