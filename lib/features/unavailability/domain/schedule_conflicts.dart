import '../../events/domain/event_datetime.dart';
import '../../events/domain/event_models.dart';

/// Uma escala em que a pessoa já está, vista pelo dia civil.
typedef ScheduledDay = ({Event event, List<String> roles});

/// Os dias em que esta pessoa já está escalada, pelo dia civil **no fuso da
/// equipe** — é esse dia que o calendário de indisponibilidade marca.
///
/// Existe para o aviso antes de marcar "não posso": quem avisa num domingo em
/// que já está na escala precisa saber que o recado vai chegar a quem lidera,
/// em vez de achar que marcar o dia resolveu a troca. Com duas escalas no
/// mesmo dia (a equipe que escala por culto), as funções das duas se juntam
/// no recado — o dia é um só para quem não pode — e a escala é a primeira.
Map<DateTime, ScheduledDay> scheduledDaysFor(
  Iterable<Event> events,
  String? membershipId,
) {
  final days = <DateTime, ScheduledDay>{};
  if (membershipId == null || membershipId.isEmpty) return days;

  for (final event in events) {
    final roles = event.personalRolesFor(membershipId);
    if (roles.isEmpty) continue;
    final timezone =
        event.timezone.isEmpty ? 'America/Sao_Paulo' : event.timezone;
    final local = eventLocalTime(event.startsAt, timezone);
    final day = DateTime(local.year, local.month, local.day);
    final anterior = days[day];
    days[day] = anterior == null
        ? (event: event, roles: roles)
        : (
            event: anterior.event,
            roles: [
              ...anterior.roles,
              for (final role in roles)
                if (!anterior.roles.contains(role)) role,
            ],
          );
  }
  return days;
}

/// "dom 4/10 (Ministra, Vocal e Violão)" — o dia e o que a pessoa faz nele.
String scheduledDayPhrase(DateTime day, ScheduledDay scheduled) {
  const weekdays = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];
  final roles = scheduled.roles;
  final joined = roles.length == 1
      ? roles.single
      : '${roles.sublist(0, roles.length - 1).join(', ')} e ${roles.last}';
  return '${weekdays[day.weekday - 1]} ${day.day}/${day.month} ($joined)';
}

/// Os dias civis, no fuso da equipe, que já têm escala publicada. Quem não
/// lidera não avisa mais "não posso" neles: combina com quem lidera. Conta
/// cada culto: a vigília que passa da meia-noite fecha os dois dias.
Set<DateTime> publishedDaysFor(Iterable<Event> events) {
  final days = <DateTime>{};
  for (final event in events) {
    if (event.isDraft) continue;
    final timezone =
        event.timezone.isEmpty ? 'America/Sao_Paulo' : event.timezone;
    final starts = event.services.isEmpty
        ? [event.startsAt]
        : event.services.map((s) => s.startsAt);
    for (final startsAt in starts) {
      final local = eventLocalTime(startsAt, timezone);
      days.add(DateTime(local.year, local.month, local.day));
    }
  }
  return days;
}
