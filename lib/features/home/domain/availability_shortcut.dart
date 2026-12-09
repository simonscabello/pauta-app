import 'package:intl/intl.dart';

import '../../../core/date/civil_date.dart';

/// O mês que vem da disponibilidade de quem abre a Home
/// (`GET /teams/:id/unavailabilities/me/month`).
typedef AvailabilityMonth = ({
  DateTime month,
  List<DateTime> markedDays,
  List<DateTime> publishedDays,

  /// A pessoa disse "posso todos os dias" deste mês (12/2026).
  bool allFree,
});

DateTime _day(String key) {
  final p = key.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p.length > 2 ? p[2] : 1);
}

AvailabilityMonth availabilityMonthFromJson(Map<String, dynamic> json) => (
      month: _day(json['month'] as String),
      markedDays: [
        for (final d in json['markedDays'] as List<dynamic>) _day(d as String),
      ],
      publishedDays: [
        for (final d in json['publishedDays'] as List<dynamic>)
          _day(d as String),
      ],
      allFree: json['allFree'] as bool? ?? false,
    );

/// Só convida a marcar quando ainda adianta: o mês sem aviso e sem escala
/// publicada. Avisado, mostra os dias; com a escala fora, não incentiva —
/// quem não pode combina com quem lidera.
({String subtitle, bool invite}) availabilityShortcut(AvailabilityMonth? m) {
  if (m == null) {
    return (subtitle: 'Os dias em que você não pode', invite: false);
  }
  final month = capitalizeMonth(DateFormat('MMMM', 'pt_BR').format(m.month));
  final lower = month.toLowerCase();
  final marked = m.markedDays;
  if (marked.isNotEmpty) {
    final days = marked.map((d) => '${d.day}').toList();
    final list = switch (days.length) {
      1 => days.single,
      <= 3 => '${days.sublist(0, days.length - 1).join(', ')} e ${days.last}',
      final n => '$n dias',
    };
    return (subtitle: '$month avisado · $list', invite: false);
  }
  if (m.publishedDays.isNotEmpty) {
    return (subtitle: 'A escala de $lower já saiu', invite: false);
  }
  if (m.allFree) {
    return (subtitle: '$month: posso todos os dias', invite: false);
  }
  return (subtitle: 'Algum dia em $lower que você não pode?', invite: true);
}
