/// Uma música marcada como nova em alguma equipe da pessoa.
///
/// Vem de todas as equipes, e não só das escalas dela: todo mundo aprende,
/// porque um dia vai tocar. "Nova" ainda não foi tocada; "Em aprendizado" já
/// entrou numa escala que passou e continua marcada como nova.
class MyLearningSong {
  const MyLearningSong({
    required this.songId,
    required this.title,
    required this.teamId,
    required this.teamName,
    required this.learning,
    this.artist,
  });

  factory MyLearningSong.fromJson(Map<String, dynamic> json) => MyLearningSong(
        songId: json['songId'] as String,
        title: json['title'] as String,
        artist: json['artist'] as String?,
        teamId: json['teamId'] as String,
        teamName: json['teamName'] as String,
        learning: json['status'] == 'LEARNING',
      );

  final String songId;
  final String title;
  final String? artist;
  final String teamId;
  final String teamName;
  final bool learning;
}

/// A legenda do atalho "Músicas novas" da Home.
///
/// **Números, e não uma lista.** A lista abre no toque. Nulo é "ainda não
/// sei" (carregando, ou a contagem falhou): a legenda fica genérica em vez de
/// afirmar um zero que ninguém contou.
String learningShortcutSubtitle(List<MyLearningSong>? songs) {
  if (songs == null) return 'Para estudar';
  if (songs.isEmpty) return 'Nada novo agora';
  final learning = songs.where((s) => s.learning).length;
  final fresh = songs.length - learning;
  return [
    if (fresh == 1) '1 nova' else if (fresh > 1) '$fresh novas',
    if (learning > 0) '$learning em aprendizado',
  ].join(' · ');
}
