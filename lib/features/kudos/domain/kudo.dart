/// Um elogio de um colega pela escala, ou os parabéns no aniversário. A equipe
/// inteira lê (ver docs/produto/elogios.md).
class Kudo {
  const Kudo({
    required this.id,
    required this.eventId,
    required this.eventStartsAt,
    required this.birthday,
    required this.authorMembershipId,
    required this.authorName,
    required this.recipientMembershipId,
    required this.recipientName,
    required this.text,
    required this.createdAt,
    required this.mine,
    required this.canDelete,
  });

  factory Kudo.fromJson(Map<String, dynamic> json) => Kudo(
        id: json['id'] as String,
        eventId: json['eventId'] as String?,
        eventStartsAt: _date(json['eventStartsAt']),
        birthday: json['birthday'] as bool? ?? false,
        authorMembershipId: json['authorMembershipId'] as String,
        authorName: json['authorName'] as String? ?? '',
        recipientMembershipId: json['recipientMembershipId'] as String,
        recipientName: json['recipientName'] as String? ?? '',
        text: json['text'] as String? ?? '',
        createdAt: _date(json['createdAt']) ?? DateTime.now(),
        mine: json['mine'] as bool? ?? false,
        canDelete: json['canDelete'] as bool? ?? false,
      );

  final String id;
  final String? eventId;
  final DateTime? eventStartsAt;
  final bool birthday;
  final String authorMembershipId;
  final String authorName;
  final String recipientMembershipId;
  final String recipientName;
  final String text;
  final DateTime createdAt;
  final bool mine;
  final bool canDelete;
}

/// Os elogios de uma escala e, para quem serviu nela, a quem ainda dá para
/// elogiar e quantos faltam.
class EventKudos {
  const EventKudos({
    required this.remaining,
    required this.recipients,
    required this.kudos,
  });

  factory EventKudos.fromJson(Map<String, dynamic> json) => EventKudos(
        remaining: json['remaining'] as int? ?? 0,
        recipients: [
          for (final id in json['recipients'] as List? ?? const [])
            id as String,
        ],
        kudos: kudoList(json),
      );

  final int remaining;
  final List<String> recipients;
  final List<Kudo> kudos;
}

List<Kudo> kudoList(Map<String, dynamic> json) => [
      for (final k in json['kudos'] as List? ?? const [])
        Kudo.fromJson(k as Map<String, dynamic>),
    ];

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;

/// Frases prontas, para quem não sabe o que escrever. Tocar numa preenche o
/// campo, que continua editável.
const kudoPresets = [
  'Mandou bem!',
  'Obrigado pela força',
  'Que ministração!',
  'Tocou demais',
  'Cantou lindo',
];

const birthdayPresets = [
  'Feliz aniversário!',
  'Parabéns! Deus abençoe seu novo ano',
  'Que alegria servir com você',
];

/// O limite do servidor (`KUDO_TEXT_MAX`).
const kudoTextMax = 280;
