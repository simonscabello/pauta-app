/// O que o motor precisa para tocar, igual nos dois motores (Android e Web).
class MetronomeConfig {
  const MetronomeConfig({
    required this.bpm,
    required this.beats,
    required this.subdivision,
    required this.accents,
    this.countIn = 0,
    this.sound = 0,
    this.mainVol = defaultMainVol,
    this.accentVol = defaultAccentVol,
  });

  static const minBpm = 30, maxBpm = 300;
  static const defaultMainVol = 0.8, defaultAccentVol = 1.0;

  final int bpm;

  /// Tempos por compasso (o BPM conta estes tempos).
  final int beats;

  /// Clicks por tempo.
  final int subdivision;

  /// Um por tempo: 0 normal, 1 acento, 2 mudo.
  final List<int> accents;

  /// Compassos de contagem antes do click, a cada começo.
  final int countIn;

  /// Índice em [soundNames].
  final int sound;
  final double mainVol;
  final double accentVol;

  MetronomeConfig copyWith({
    int? bpm,
    int? beats,
    int? subdivision,
    List<int>? accents,
    int? countIn,
    int? sound,
    double? mainVol,
    double? accentVol,
  }) =>
      MetronomeConfig(
        bpm: (bpm ?? this.bpm).clamp(minBpm, maxBpm),
        beats: beats ?? this.beats,
        subdivision: subdivision ?? this.subdivision,
        accents: accents ?? this.accents,
        countIn: countIn ?? this.countIn,
        sound: sound ?? this.sound,
        mainVol: mainVol ?? this.mainVol,
        accentVol: accentVol ?? this.accentVol,
      );
}

/// Os timbres, na ordem do `Sequencer.kt` e do `pauta-web.js`.
const soundNames = ['Madeira', 'Digital', 'Cowbell', 'Clave'];

/// Os compassos que a música aceita, na ordem do seletor (a API confere a
/// mesma lista em `TIME_SIGNATURES`).
const timeSignatures = ['4/4', '3/4', '2/4', '5/4', '6/8', '7/8', '12/8'];

/// Compassos de contagem de entrada que dá para escolher.
const countInOptions = {
  0: 'Sem contagem',
  1: '1 compasso',
  2: '2 compassos',
  4: '4 compassos',
};

/// Como um compasso vira tempos e clicks.
class Meter {
  const Meter(this.beats, this.subdivisions, this.defaultSubdivision);

  final int beats;

  /// Clicks por tempo que fazem sentido neste compasso, com o nome.
  final Map<int, String> subdivisions;
  final int defaultSubdivision;

  /// Acento só no primeiro tempo.
  List<int> get defaultAccents => [for (var i = 0; i < beats; i++) i == 0 ? 1 : 0];
}

const _simple = {
  1: 'Só o tempo',
  2: 'Colcheias',
  3: 'Tercinas',
  4: 'Semicolcheias',
};

/// Em 6/8 e 12/8 o tempo é a semínima pontuada, com as três colcheias por
/// dentro: é como a equipe conta ("60 em 6/8" são dois tempos de 60), e não
/// seis colcheias a 180. Por isso as colcheias já vêm ligadas.
const _compound = {1: 'Só o tempo', 3: 'Colcheias', 6: 'Semicolcheias'};

/// Em 7/8 o tempo é a colcheia: sete tempos, contados um a um.
const _eighths = {1: 'Só o tempo', 2: 'Semicolcheias'};

Meter meterOf(String? timeSignature) => switch (timeSignature) {
      '2/4' => const Meter(2, _simple, 1),
      '3/4' => const Meter(3, _simple, 1),
      '5/4' => const Meter(5, _simple, 1),
      '6/8' => const Meter(2, _compound, 3),
      '7/8' => const Meter(7, _eighths, 1),
      '12/8' => const Meter(4, _compound, 3),
      _ => const Meter(4, _simple, 1),
    };

/// O que cada pessoa escolhe para o click de uma música, no próprio aparelho
/// (subdivisão, contagem e acentos). A música só diz BPM e compasso.
class Rhythm {
  const Rhythm({this.subdivision, this.countIn = 0, this.accents});

  final int? subdivision;
  final int countIn;
  final List<int>? accents;

  /// Sem o que não serve para este compasso: a liderança pode ter trocado o
  /// compasso da música depois de a pessoa escolher.
  (int subdivision, int countIn, List<int> accents) resolve(Meter meter) => (
        meter.subdivisions.containsKey(subdivision)
            ? subdivision!
            : meter.defaultSubdivision,
        countInOptions.containsKey(countIn) ? countIn : 0,
        accents != null &&
                accents!.length == meter.beats &&
                accents!.every((s) => s >= 0 && s <= 2)
            ? accents!
            : meter.defaultAccents,
      );

  Map<String, dynamic> toJson() => {
        if (subdivision != null) 'subdivision': subdivision,
        'countIn': countIn,
        if (accents != null) 'accents': accents,
      };

  factory Rhythm.fromJson(Map<String, dynamic> json) => Rhythm(
        subdivision: json['subdivision'] as int?,
        countIn: json['countIn'] as int? ?? 0,
        accents: (json['accents'] as List?)?.whereType<int>().toList(),
      );
}
