import 'event_models.dart';

/// Um trecho da ordem do culto: as músicas **seguidas** do mesmo momento, ou
/// um item só (oração, avisos, pregação).
///
/// Só as seguidas: se a oferta cai entre dois louvores, o louvor aparece duas
/// vezes, porque a lista é a ordem do culto.
class OrderBlock {
  OrderBlock.songs(EventSong first)
      : songs = [first],
        item = null;
  OrderBlock.item(EventServiceItem this.item) : songs = const [];

  final List<EventSong> songs;
  final EventServiceItem? item;

  /// Nulo no item e nas músicas sem momento.
  String? get moment => songs.firstOrNull?.momentText;

  List<ServiceEntry> get entries => [if (item case final item?) item, ...songs];
}

List<OrderBlock> orderBlocks(Iterable<ServiceEntry> order) {
  final blocks = <OrderBlock>[];
  for (final entry in order) {
    switch (entry) {
      case EventServiceItem():
        blocks.add(OrderBlock.item(entry));
      case EventSong():
        final last = blocks.lastOrNull;
        if (last != null &&
            last.item == null &&
            last.moment == entry.momentText) {
          last.songs.add(entry);
        } else {
          blocks.add(OrderBlock.songs(entry));
        }
    }
  }
  return blocks;
}

/// Uma linha da lista de músicas: o título do momento, ou o que acontece.
sealed class SetlistRow {}

class MomentRow extends SetlistRow {
  MomentRow(this.block, this.blockIndex);

  final OrderBlock block;
  final int blockIndex;

  /// As músicas sem momento só ganham título no culto em que outras têm: sem
  /// ele, pareceriam do momento de cima.
  String get title => block.moment ?? 'Sem momento';
}

class EntryRow extends SetlistRow {
  EntryRow(this.entry, {this.blockIndex = 0});

  final ServiceEntry entry;
  final int blockIndex;
}

/// As linhas de um culto, com um título por momento. Culto em que nenhuma
/// música tem momento continua uma lista só, sem título.
List<SetlistRow> setlistRows(List<ServiceEntry> order) {
  final blocks = orderBlocks(order);
  final titled = blocks.any((b) => b.moment != null);
  return [
    for (final (i, block) in blocks.indexed) ...[
      if (titled && block.item == null) MomentRow(block, i),
      for (final entry in block.entries) EntryRow(entry, blockIndex: i),
    ],
  ];
}

/// A ordem depois de arrastar a linha [from] para [to] (já sem ela na lista).
/// A música solta embaixo de outro momento passa a ser dele.
List<ServiceEntry> moveSetlistEntry(
  List<ServiceEntry> order,
  int from,
  int to,
) {
  final rows = setlistRows(order);
  var entry = (rows.removeAt(from) as EntryRow).entry;
  if (entry is EventSong && to > 0) {
    final above = switch (rows[to - 1]) {
      MomentRow(:final block) => block.songs.first,
      EntryRow(entry: final EventSong song) => song,
      // Logo depois da oração ou dos avisos ela fica com o momento que tem.
      EntryRow() => entry,
    };
    if (above.momentText != entry.momentText) {
      entry = entry.withMoment(above.momentChoice);
    }
  }
  rows.insert(to, EntryRow(entry));
  return [for (final row in rows.whereType<EntryRow>()) row.entry];
}

/// A ordem com o trecho [from] inteiro na posição [to].
List<ServiceEntry> moveSetlistBlock(
  List<ServiceEntry> order,
  int from,
  int to,
) {
  final blocks = orderBlocks(order);
  blocks.insert(to, blocks.removeAt(from));
  return [for (final block in blocks) ...block.entries];
}

/// Põe uma música nova: no fim do momento dela, se o culto já tem esse
/// momento, ou no fim do culto.
void addToSetlist(List<ServiceEntry> order, EventSong song) {
  final last = song.momentText == null
      ? -1
      : order.lastIndexWhere(
          (e) => e is EventSong && e.momentText == song.momentText,
        );
  order.insert(last < 0 ? order.length : last + 1, song);
}
