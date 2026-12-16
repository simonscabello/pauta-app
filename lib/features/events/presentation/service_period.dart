import 'package:flutter/widgets.dart';

import '../../../core/theme/app_icons.dart';
import '../domain/event_datetime.dart';
import '../domain/event_models.dart';

/// Sol para o culto de dia, lua a partir das 18:00 (12/2026, no lugar da
/// igrejinha): de relance se sabe qual dos dois cultos é.
IconData servicePeriodIcon(DateTime startsAt, String timezone) =>
    eventLocalTime(startsAt, timezone).hour < 18 ? AppIcons.sun : AppIcons.moon;

/// O culto ao lado do sol ou da lua: só a hora quando o nome é o período
/// ("Manhã", "Culto da Noite", "Culto"), que o ícone já diz; um nome próprio
/// ("Culto de Jovens") continua.
String serviceTimeText(String label, DateTime startsAt, String timezone) =>
    _periodLabel.hasMatch(label.trim())
        ? formatEventTime(startsAt, timezone)
        : serviceNameAndTime(label, startsAt, timezone);

final _periodLabel = RegExp(
  r'^(culto( d[aeo])?)?\s*(manhã|manha|tarde|noite)?$',
  caseSensitive: false,
);

/// Os cultos dentro de uma frase, cada um com o seu sol ou lua: "☀ 08:30  ☾ 19:00".
List<InlineSpan> serviceTimeSpans(
  List<EventService> services,
  String timezone,
  TextStyle? style,
) =>
    [
      for (final (i, service) in services.indexed) ...[
        if (i > 0) const TextSpan(text: '  '),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Icon(
              servicePeriodIcon(service.startsAt, timezone),
              size: (style?.fontSize ?? 14) + 2,
              color: style?.color,
            ),
          ),
        ),
        TextSpan(
          text: serviceTimeText(service.label, service.startsAt, timezone),
        ),
      ],
    ];

/// Ícone e hora do culto, numa linha: "☀ 08:30".
class ServiceTimeLabel extends StatelessWidget {
  const ServiceTimeLabel({
    super.key,
    required this.label,
    required this.startsAt,
    required this.timezone,
    this.style,
    this.iconColor,
  });

  final String label;
  final DateTime startsAt;
  final String timezone;
  final TextStyle? style;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final size = (style?.fontSize ?? 14) + 2;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          servicePeriodIcon(startsAt, timezone),
          size: size,
          color: iconColor ?? style?.color,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            serviceTimeText(label, startsAt, timezone),
            style: style,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
