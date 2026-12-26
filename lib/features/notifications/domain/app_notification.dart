/// Uma notificação da lista: o mesmo aviso que tocou no celular.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.route,
    required this.teamId,
    required this.teamName,
    required this.sentAt,
    this.body,
    this.unread = false,
  });

  final String id;
  final String kind;
  final String title;
  final String? body;
  final String route;
  final String teamId;
  final String teamName;
  final DateTime sentAt;
  final bool unread;

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'] as String,
        kind: json['kind'] as String,
        title: json['title'] as String,
        body: json['body'] as String?,
        route: json['route'] as String? ?? '/inicio',
        teamId: json['teamId'] as String,
        teamName: json['teamName'] as String,
        sentAt: DateTime.parse(json['sentAt'] as String),
        unread: json['unread'] as bool? ?? false,
      );
}

/// Os trechos da lista, sem os vazios. [now] e as datas no fuso do aparelho.
List<({String title, List<AppNotification> items})> notificationSections(
  List<AppNotification> items,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  final week = DateTime(now.year, now.month, now.day - 6);
  bool since(AppNotification item, DateTime start) =>
      !item.sentAt.toLocal().isBefore(start);

  return [
    (title: 'Hoje', items: items.where((i) => since(i, today)).toList()),
    (
      title: 'Últimos 7 dias',
      items: items.where((i) => since(i, week) && !since(i, today)).toList(),
    ),
    (title: 'Mais antigas', items: items.where((i) => !since(i, week)).toList()),
  ].where((section) => section.items.isNotEmpty).toList();
}
