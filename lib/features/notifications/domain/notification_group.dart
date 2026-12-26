/// Um tipo de aviso que a pessoa pode desligar. Os [id] são os do servidor
/// (`notification-groups.ts`).
class NotificationGroup {
  const NotificationGroup(this.id, this.title, [this.subtitle]);

  final String id;
  final String title;
  final String? subtitle;
}

const scheduleNotificationGroups = [
  NotificationGroup(
    'PRESENCE',
    'Confirmar presença',
    'Quando você ainda não respondeu',
  ),
  NotificationGroup(
    'SERVICE',
    'Ensaio e culto',
    'Lembrete do ensaio, da véspera e do dia',
  ),
  NotificationGroup(
    'SONGS',
    'Músicas da escala',
    'Músicas definidas, trocadas ou para ouvir',
  ),
  NotificationGroup(
    'AVAILABILITY',
    'Disponibilidade do mês',
    'Lembrete para avisar os dias em que não pode',
  ),
];

const teamNotificationGroups = [
  NotificationGroup('TEAM_EVENTS', 'Eventos da equipe'),
  NotificationGroup('COVER', 'Pedidos para cobrir'),
  NotificationGroup('KUDOS', 'Elogios e parabéns'),
  NotificationGroup('SUGGESTIONS', 'Sugestões de músicas'),
];

const leaderNotificationGroups = [
  NotificationGroup(
    'LEADER_PRESENCE',
    'Imprevistos e coberturas',
    'Quem não pode servir e quem pode cobrir',
  ),
  NotificationGroup('LEADER_MEMBERS', 'Entrada na equipe'),
];
