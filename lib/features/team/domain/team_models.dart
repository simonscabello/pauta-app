import '../../../core/date/civil_date.dart';
import '../../../shared/domain/person_fields.dart';

class Position {
  const Position({
    required this.id,
    required this.name,
    required this.category,
    this.sortOrder = 0,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String category;
  final int sortOrder;
  final bool isActive;

  bool get isVocal => category == 'VOCAL';
  bool get isInstrument => category == 'INSTRUMENT';

  /// Multimídia e som: apoio ao culto, fora da banda.
  bool get isTech => category == 'TECH';

  factory Position.fromJson(Map<String, dynamic> json) {
    return Position(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String,
      sortOrder: json['sortOrder'] as int? ?? 0,
      isActive: json['isActive'] as bool? ?? true,
    );
  }
}

class Member {
  const Member({
    required this.id,
    required this.displayName,
    required this.role,
    required this.hasAccount,
    this.isGuest = false,
    required this.positions,
    this.phone,
    this.email,
    this.avatarUrl,
    this.birthDate,
    this.gender,
    this.notes,
    this.onLeave = false,
    this.leaveUntil,
    this.leaveReason,
    this.leaveOverdue = false,
  });

  final String id;
  final String displayName;
  final String role;

  /// false = cadastrado pelo líder, ainda sem conta no app.
  final bool hasAccount;

  /// De fora da equipe: de outro ministério da igreja ou convidado de outra
  /// igreja. Não tem conta e não é integrante; só entra nas escalas.
  final bool isGuest;
  final List<Position> positions;
  final String? phone;
  final String? email;

  /// Foto da conta, quando o integrante tem uma. Membro sem conta cai no
  /// desenho da pessoa (`BrandAvatar`).
  final String? avatarUrl;

  /// Nascimento e gênero **vêm da conta**, não da ficha da equipe: são da
  /// pessoa, e quem os preenche é ela, em Perfil → Meus dados. Por isso são
  /// nulos para quem ainda não criou conta — e a tela diz isso, em vez de
  /// mostrar um traço que parece cadastro esquecido.
  final DateTime? birthDate;
  final Gender? gender;

  /// Anotação da liderança. Nulo para quem é MEMBER — e é nulo de verdade: o
  /// servidor não manda o campo, a tela não o esconde.
  final String? notes;

  /// Afastamento temporário. Ligado e desligado à mão por quem lidera; a data
  /// é **previsão** de retorno, e não um gatilho — ninguém volta para a escala
  /// porque o calendário virou.
  final bool onLeave;
  final DateTime? leaveUntil;
  final String? leaveReason;

  /// A previsão passou e o afastamento continua ligado. Não é erro: é a decisão
  /// de quem lidera esperando ser tomada.
  final bool leaveOverdue;

  bool get isOwner => role == 'OWNER';
  bool get canManage => role == 'OWNER' || role == 'LEADER';

  String get roleLabel => switch (role) {
        'OWNER' => 'Dono',
        'LEADER' => 'Líder',
        _ => 'Membro',
      };

  /// "Em afastamento", "Em afastamento até 12 de março".
  ///
  /// Substantivo em vez de adjetivo: "Afastado" erraria o gênero de metade da
  /// equipe, e o app não sabe o de quem não preencheu.
  ///
  /// Uma frase só, montada aqui e não em cada tela: a etiqueta aparece na
  /// lista, na ficha e no seletor da escalação, e três montagens diferentes da
  /// mesma informação já custaram caro neste app.
  String get leaveLabel {
    if (!onLeave) return '';
    if (leaveUntil != null) {
      return 'Em afastamento até ${formatBirthday(leaveUntil!)}';
    }
    return 'Em afastamento';
  }

  /// Quantos dias faltam para o aniversário. Nulo quando não há data.
  int? get daysToBirthday =>
      birthDate == null ? null : daysUntilBirthday(birthDate!);

  /// Telefone só com dígitos, para o link do WhatsApp. Nulo quando não dá para
  /// montar um número — melhor não oferecer o botão do que abrir uma conversa
  /// com ninguém.
  String? get phoneDigits {
    final digits = phone?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
    // 10 = fixo com DDD, 11 = celular com DDD. Abaixo disso é ramal, recado ou
    // um número pela metade.
    if (digits.length < 10) return null;
    // O WhatsApp exige o código do país. Quem digitou o DDD e mais nada está
    // no Brasil — o app não tem equipe fora daqui, e assumir 55 é melhor que
    // não abrir nada.
    return digits.length <= 11 ? '55$digits' : digits;
  }

  factory Member.fromJson(Map<String, dynamic> json) {
    return Member(
      id: json['id'] as String,
      displayName: json['displayName'] as String,
      role: json['role'] as String,
      hasAccount: json['hasAccount'] as bool? ?? false,
      isGuest: json['isGuest'] as bool? ?? false,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      birthDate: parseDateKey(json['birthDate'] as String?),
      gender: Gender.fromApi(json['gender'] as String?),
      notes: json['notes'] as String?,
      onLeave: json['onLeave'] as bool? ?? false,
      leaveUntil: parseDateKey(json['leaveUntil'] as String?),
      leaveReason: json['leaveReason'] as String?,
      leaveOverdue: json['leaveOverdue'] as bool? ?? false,
      positions: (json['positions'] as List<dynamic>? ?? [])
          .map((e) => Position.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class Team {
  const Team({
    required this.id,
    required this.name,
    required this.timezone,
    this.scheduleMode = 'DAY',
    this.memberCount = 0,
    this.aiAssistantsEnabled = true,
  });

  final String id;
  final String name;
  final String timezone;

  /// Uma escala por dia (`DAY`) ou por culto (`SERVICE`).
  final String scheduleMode;
  final int memberCount;

  /// Desligado pela liderança, a equipe some do MCP para todo mundo.
  final bool aiAssistantsEnabled;

  factory Team.fromJson(Map<String, dynamic> json) {
    return Team(
      id: json['id'] as String,
      name: json['name'] as String,
      timezone: json['timezone'] as String? ?? 'America/Sao_Paulo',
      scheduleMode: json['scheduleMode'] as String? ?? 'DAY',
      memberCount: json['memberCount'] as int? ?? 0,
      aiAssistantsEnabled: json['aiAssistantsEnabled'] as bool? ?? true,
    );
  }
}

/// O tipo de uma regra da escala.
enum ScheduleRuleKind {
  together('TOGETHER'),
  apart('APART'),
  maxPerMonth('MAX_PER_MONTH');

  const ScheduleRuleKind(this.api);
  final String api;

  static ScheduleRuleKind? fromApi(Object? value) =>
      values.where((k) => k.api == value).firstOrNull;
}

/// O que quem lidera sabe da equipe e o cadastro não diz: quem vai junto,
/// quem nunca fica na mesma escala e o limite de escalas no mês de alguém. O
/// Copiloto de Escalas e os Sugeridos seguem; escalar à mão continua livre.
class ScheduleRule {
  const ScheduleRule({
    required this.id,
    required this.kind,
    required this.membershipId,
    required this.name,
    this.otherMembershipId,
    this.otherName,
    this.maxPerMonth,
  });

  final String id;
  final ScheduleRuleKind kind;
  final String membershipId;
  final String name;
  final String? otherMembershipId;
  final String? otherName;
  final int? maxPerMonth;

  /// "Kelly e Marli" ou "Bia".
  String get people => otherName == null ? name : '$name e $otherName';

  String get description => switch (kind) {
        ScheduleRuleKind.together => 'Vão juntos: quando um entra, o outro também',
        ScheduleRuleKind.apart => 'Nunca na mesma escala',
        ScheduleRuleKind.maxPerMonth => maxPerMonth == 1
            ? 'No máximo 1 escala no mês'
            : 'No máximo $maxPerMonth escalas no mês',
      };

  /// `null` para um tipo que este app ainda não conhece: a linha some em vez
  /// de quebrar a lista.
  static ScheduleRule? fromJson(Map<String, dynamic> json) {
    final kind = ScheduleRuleKind.fromApi(json['kind']);
    if (kind == null) return null;
    return ScheduleRule(
      id: json['id'] as String,
      kind: kind,
      membershipId: json['membershipId'] as String,
      name: json['name'] as String? ?? '',
      otherMembershipId: json['otherMembershipId'] as String?,
      otherName: json['otherName'] as String?,
      maxPerMonth: (json['maxPerMonth'] as num?)?.toInt(),
    );
  }

  static List<ScheduleRule> listFromJson(List<dynamic> data) => [
        for (final e in data)
          if (ScheduleRule.fromJson(e as Map<String, dynamic>) case final r?) r,
      ];
}
