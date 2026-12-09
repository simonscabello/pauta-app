/// As letras de um culto num texto só, na ordem, para colar no programa de
/// projeção. Nulo quando nenhuma música tem letra no Pauta.
String? buildServiceLyricsText(
  Iterable<({String title, String? lyrics})> songs,
) {
  final orderedSongs = songs.toList(growable: false);
  if (!orderedSongs.any((song) => song.lyrics?.trim().isNotEmpty == true)) {
    return null;
  }

  final entries = [
    for (final song in orderedSongs)
      song.lyrics?.trim().isNotEmpty == true
          ? '${song.title}\n\n${song.lyrics!.trim()}'
          : '${song.title}\n(sem letra no Pauta)',
  ];

  return entries.join('\n\n---\n\n');
}
