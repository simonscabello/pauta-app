import 'package:flutter/widgets.dart';

import '../../../core/theme/app_icons.dart';
import '../domain/event_datetime.dart';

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
