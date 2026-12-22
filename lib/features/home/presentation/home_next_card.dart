import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_button_styles.dart';
import '../../../shared/widgets/app_hero_card.dart';
import '../../../shared/widgets/position_icon.dart';
import '../../events/application/attendance_queue.dart';
import '../../events/domain/event_datetime.dart';
import '../../events/domain/event_models.dart';
import '../../events/presentation/event_detail_screen.dart';
import '../../events/presentation/event_schedule_facts.dart';
import '../../events/presentation/service_period.dart';
import '../../team/domain/position_visuals.dart';

/// A sobrancelha da manchete: "HOJE · MINHA ESCALA".
///
/// Com o quando na frente, o "próxima" já está dito e sai: "EM 3 DIAS · MINHA
/// PRÓXIMA ESCALA" quebrava em duas linhas ao lado da seta no celular de 360
/// (12/2026). O "minha" fica, porque é ele que diz que a escala é a sua, e não
/// a da equipe.
///
/// Rascunho só chega aqui para quem gerencia — a equipe não recebe escala não
/// publicada. Dizer isso na sobrancelha evita que quem monta a escala leia o
/// próprio rascunho como compromisso firmado.
String heroEyebrow({required int? daysAway, required bool isDraft}) {
  final when = switch (daysAway) {
    0 => 'HOJE',
    1 => 'AMANHÃ',
    // Até um mês: além disso a contagem não ajuda a se preparar.
    final days? when days >= 2 && days <= 30 => 'EM $days DIAS',
    _ => null,
  };
  final parts = [
    if (when != null) ...[when, 'MINHA ESCALA'] else 'MINHA PRÓXIMA ESCALA',
    if (isDraft) 'RASCUNHO',
  ];
  return parts.join(' · ');
}

/// A manchete da Home: **a sua** próxima escala.
///
/// A agenda destaca a próxima escala da equipe; esta destaca a próxima em que
/// você entra. Quase sempre são a mesma escala — e é exatamente por isso que a
/// diferença precisa estar dita na sobrancelha: quando a equipe toca no domingo
/// e você só no seguinte, a agenda respondia "domingo" a quem perguntou "quando
/// eu toco?".
///
/// Mesma casca da manchete da agenda ([AppHeroCard]), outro conteúdo. O que
/// entra aqui é o que a pessoa precisa para se preparar, na ordem em que ela
/// pergunta: quando, onde eu entro, quando é o ensaio e quem ministra.
///
/// **Nada é inventado para preencher a linha.** Sem ensaio, não há linha de
/// ensaio; sem ministrante, não há linha de ministrante.
///
/// A contagem de músicas saiu daqui em 12/2026: "Músicas 1" não ajudava a se
/// preparar, e a escala mostra as músicas a um toque.
class MyNextScheduleCard extends StatelessWidget {
  const MyNextScheduleCard({
    super.key,
    required this.event,
    required this.positions,
    this.following,
    this.daysAway,
    this.sameDay = const [],
    this.needsAnswer = false,
    this.myMembershipId,
  });

  /// O vínculo de quem vê o cartão: quando é a própria pessoa quem ministra,
  /// o cartão diz "Você".
  final String? myMembershipId;

  /// Ainda falta responder se vem. A resposta é dada na tela da escala.
  final bool needsAnswer;

  final Event event;

  /// As outras escalas suas no mesmo dia (equipe que escala por culto).
  final List<({Event event, List<String> roles})> sameDay;

  /// Dias civis até a escala (0 hoje, 1 amanhã). Vira o começo da sobrancelha
  /// — "HOJE · MINHA ESCALA" — no lugar do aviso que repetia a
  /// manchete logo abaixo dela.
  final int? daysAway;

  /// As funções em que a pessoa está escalada nesta escala. Nunca vazio: sem
  /// função não haveria escala minha para mostrar.
  final List<String> positions;

  /// A escala seguinte **em que você entra**, quando existe.
  ///
  /// **Uma linha, e não um bloco.** A Home teve por um tempo um grupo
  /// "Próximas escalas" com três linhas da equipe — que é exatamente o que a
  /// aba Agenda mostra, e ocupando um terço da tela para isso. A pergunta que
  /// sobrava depois da manchete era só "e depois, quando eu toco de novo?", e
  /// ela cabe numa linha. O resto continua sendo trabalho da agenda.
  final Event? following;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timezone =
        event.timezone.isEmpty ? 'America/Sao_Paulo' : event.timezone;
    final minister = event.minister;
    final ministerValue = minister == null
        ? null
        : minister.membershipId == myMembershipId
            ? 'Você'
            : minister.displayName;
    final rehearsal = _rehearsalValue(event, timezone);
    final pattern = {
      for (final name in positions) PositionVisuals.lineIcon(name),
    }.toList();

    return AppHeroCard(
      onTap: () => context.push('/agenda/${event.id}'),
      patternIcons: pattern,
      padding: EdgeInsets.zero,
      // Duas partes: em cima o que se lê primeiro (quando, e o que você faz);
      // embaixo, separados por um fio, os detalhes para se preparar.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        heroEyebrow(daysAway: daysAway, isDraft: event.isDraft),
                        style: AppTypography.eyebrow(context).copyWith(
                          color: AppColors.onHeroVariant,
                        ),
                      ),
                    ),
                    // A seta diz que o cartão abre a escala.
                    const Icon(
                      AppIcons.caretRight,
                      size: 22,
                      color: AppColors.onHeroVariant,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  heroDateText(
                    context,
                    formatEventWeekdayDate(event.startsAt, timezone),
                  ),
                  style: theme.textTheme.displaySmall?.copyWith(
                    color: AppColors.onHero,
                  ),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
                if (event.hasTitle) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    event.title!,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: AppColors.onHeroVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                // Onde você entra, em lima: a cor de contraste da marca vai
                // para o que é só seu.
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final name in positions) PositionChip(name: name),
                  ],
                ),
              ],
            ),
          ),
          const HeroDivider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Cada fato com a largura que precisa. Em três colunas iguais o
                // "Noite 19:00" não cabia num terço do celular estreito e era
                // cortado, com espaço sobrando ao lado do ensaio.
                // O que não couber desce para a linha de baixo, inteiro.
                // De ponta a ponta (12/2026): o primeiro na margem esquerda, o
                // último na direita, e a sobra dividida entre eles.
                _Facts(
                  facts: [
                    _Fact(
                      label: event.services.length > 1 ? 'Cultos' : 'Culto',
                      // Um culto por linha, com sol ou lua no lugar de "Manhã"
                      // e "Noite", como na escala (12/2026).
                      services: event.displayServices,
                      timezone: timezone,
                    ),
                    if (rehearsal != null)
                      _Fact(label: 'Ensaio', value: rehearsal),
                    if (ministerValue != null)
                      _Fact(label: 'Ministrante', value: ministerValue),
                  ],
                ),
                if (sameDay.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  _AlsoThisDay(entries: sameDay),
                ],
                if (following != null || needsAnswer) ...[
                  const SizedBox(height: AppSpacing.md),
                  const HeroDivider(),
                  const SizedBox(height: AppSpacing.md),
                  // Com a fonte do celular aumentada o botão desce: ao lado
                  // dele sobrava "E d…" da escala seguinte.
                  if (following != null &&
                      needsAnswer &&
                      MediaQuery.textScalerOf(context).scale(10) > 13) ...[
                    _AfterThis(event: following!),
                    const SizedBox(height: AppSpacing.md),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _ConfirmButton(eventId: event.id),
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(
                          child: following == null
                              ? const SizedBox.shrink()
                              : _AfterThis(event: following!),
                        ),
                        if (needsAnswer) ...[
                          const SizedBox(width: AppSpacing.md),
                          _ConfirmButton(eventId: event.id),
                        ],
                      ],
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// "sábado · 19:30", ou "No dia · 19:30". Nulo quando não há ensaio — e a
  /// coluna some.
  ///
  /// A ausência de ensaio é dita na agenda ("Sem ensaio") porque lá a linha
  /// pertence à escala e quem a recebe precisa saber que não haverá. Aqui a
  /// pergunta é outra — "o que eu preciso fazer?" —, e uma coluna para dizer
  /// que não há nada a fazer é espaço gasto.
  static String? _rehearsalValue(Event event, String timezone) {
    final rehearsalAt = event.rehearsalAt;
    if (rehearsalAt == null) return null;

    final time = formatEventTime(rehearsalAt, timezone);
    if (isSameLocalDay(rehearsalAt, event.startsAt, timezone)) {
      return 'No dia\n$time';
    }
    final day = formatEventWeekdayName(rehearsalAt, timezone);
    return '${day[0].toUpperCase()}${day.substring(1)}\n$time';
  }
}


/// "Confirmo" direto na manchete, para quem ainda não respondeu.
///
/// O mesmo caminho da tela da escala ([respondToService]): sem rede, a
/// resposta espera a conexão, e aí o botão dá lugar a "Confirmado".
class _ConfirmButton extends ConsumerStatefulWidget {
  const _ConfirmButton({required this.eventId});

  final String eventId;

  @override
  ConsumerState<_ConfirmButton> createState() => _ConfirmButtonState();
}

class _ConfirmButtonState extends ConsumerState<_ConfirmButton> {
  bool _sending = false;

  Future<void> _confirm() async {
    setState(() => _sending = true);
    try {
      await respondToService(context, ref, widget.eventId, true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = (widget.eventId, AttendanceKind.service);
    final queued = ref.watch(
      attendanceQueueProvider.select((items) => items[key]?.answer),
    );
    if (queued == true) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(AppIcons.check, size: 18, color: AppColors.onHero),
          const SizedBox(width: AppSpacing.xs),
          Text(
            'Confirmado',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppColors.onHero,
                ),
          ),
        ],
      );
    }
    return FilledButton.icon(
      onPressed: _sending ? null : _confirm,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.onHero,
        foregroundColor: AppColors.brandInk,
      ).merge(AppButtonStyles.compact),
      icon: const Icon(AppIcons.check, size: 18),
      label: const Text('Confirmo'),
    );
  }
}

/// "E depois: Domingo, 20 de setembro" — a sua escala seguinte, numa linha.
///
/// Fica **dentro** da manchete, e não num bloco abaixo dela: é a continuação
/// da mesma frase ("você toca dia 13… e depois dia 20"), e um cartão próprio
/// daria a duas datas o mesmo peso, quando só a primeira é a que a pessoa veio
/// buscar. Sem escala seguinte, a linha não existe — nada é inventado para
/// preencher a manchete.
class _AfterThis extends StatelessWidget {
  const _AfterThis({required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppColors.onHeroVariant,
        );
    final timezone =
        event.timezone.isEmpty ? 'America/Sao_Paulo' : event.timezone;

    return Row(
      children: [
        const Icon(
          AppIcons.repeat,
          size: 18,
          color: AppColors.onHeroVariant,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'E depois: '
                      '${formatEventWeekdayDate(event.startsAt, timezone)}',
                ),
                // Por culto, a seguinte pode ser no mesmo domingo: a hora é o
                // que a separa da manchete.
                if (event.serviceTag != null) ...[
                  const TextSpan(text: ' · '),
                  ...serviceTimeSpans(event.displayServices, timezone, style),
                ],
              ],
            ),
            style: style,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Os fatos da escala: cultos, ensaio e quem ministra.
///
/// **Cabendo numa linha, de ponta a ponta**, como um `Wrap` com
/// `spaceBetween`: o primeiro na margem esquerda, o último na direita, com
/// rótulo e valor alinhados por ela.
///
/// **Não cabendo, uma tabela** (12/2026): uma linha por fato, o rótulo
/// encostado na margem esquerda e o valor na direita, e os cultos lado a lado
/// ("08:30 · 19:00"). No celular de 360 (S23) a quebra do `Wrap` deixava dois
/// fatos em cima, um de cada lado, e o ministrante sozinho embaixo, com o
/// ensaio partido em duas linhas na margem direita.
class _Facts extends StatelessWidget {
  const _Facts({required this.facts});

  final List<_Fact> facts;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final row = facts.fold(0.0, (sum, fact) => sum + fact.width(context)) +
            AppSpacing.xl * (facts.length - 1);
        if (row <= constraints.maxWidth) {
          return Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.md,
            children: [
              for (final (i, fact) in facts.indexed)
                i > 0 && i == facts.length - 1 ? fact.alignedEnd() : fact,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, fact) in facts.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              fact.inTable(),
            ],
          ],
        );
      },
    );
  }
}

/// Um fato da escala: o rótulo pequeno em cima e o valor embaixo, ou, na
/// tabela, o rótulo ao lado.
class _Fact extends StatelessWidget {
  const _Fact({
    required this.label,
    this.value,
    this.services,
    this.timezone,
    this.alignEnd = false,
    this.inTableRow = false,
  }) : assert(value != null || (services != null && timezone != null));

  final String label;
  final String? value;

  /// No lugar de [value]: um culto por linha, com o sol ou a lua.
  final List<EventService>? services;
  final String? timezone;

  /// Encostado na margem direita: rótulo e valor alinhados por ela.
  final bool alignEnd;

  /// Na tabela: o rótulo à esquerda e o valor à direita, na mesma linha.
  final bool inTableRow;

  _Fact alignedEnd() => _Fact(
        label: label,
        value: value,
        services: services,
        timezone: timezone,
        alignEnd: true,
      );

  /// Na tabela o valor tem o resto da linha: o ensaio sai numa só ("No dia ·
  /// 10:45"), e não partido como na coluna.
  _Fact inTable() => _Fact(
        label: label,
        value: value?.replaceAll('\n', ' · '),
        services: services,
        timezone: timezone,
        alignEnd: true,
        inTableRow: true,
      );

  static TextStyle _labelStyle(BuildContext context) =>
      AppTypography.eyebrow(context).copyWith(color: AppColors.onHeroVariant);

  static TextStyle _valueStyle(BuildContext context) =>
      Theme.of(context).textTheme.titleSmall!.copyWith(
            color: AppColors.onHero,
            fontWeight: FontWeight.w700,
            fontFeatures: AppTypography.tabular,
          );

  /// A largura que o fato ocupa na linha: a do rótulo ou a do valor mais
  /// comprido, medidos no mesmo estilo do texto desenhado.
  double width(BuildContext context) {
    double measure(String text, TextStyle style) =>
        _measure(context, text, style);

    final style = _valueStyle(context);
    final widths = [
      labelWidth(context),
      if (services case final services?)
        for (final service in services)
          // O ícone de [ServiceTimeLabel] não acompanha a escala do texto.
          style.fontSize! +
              2 +
              6 +
              measure(
                serviceTimeText(service.label, service.startsAt, timezone!),
                style,
              )
      else
        for (final line in value!.split('\n')) measure(line, style),
    ];
    return widths.reduce((a, b) => a > b ? a : b);
  }

  double labelWidth(BuildContext context) =>
      _measure(context, label.toUpperCase(), _labelStyle(context));

  static double _measure(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final valueStyle = _valueStyle(context);
    final labelText = Text(label.toUpperCase(), style: _labelStyle(context));

    // Sem `maxLines`: cortar o terceiro culto seria esconder um horário. Na
    // coluna, um culto por linha; na tabela, lado a lado, separados por um
    // ponto, e o que não couber desce, ainda pela margem direita.
    final Widget valueWidget;
    if (services == null) {
      valueWidget = Text(
        value!,
        style: valueStyle,
        textAlign: alignEnd ? TextAlign.end : TextAlign.start,
      );
    } else if (inTableRow) {
      valueWidget = Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.sm,
        children: [
          for (final (i, service) in services!.indexed) ...[
            if (i > 0) Text('·', style: valueStyle),
            ServiceTimeLabel(
              label: service.label,
              startsAt: service.startsAt,
              timezone: timezone!,
              style: valueStyle,
            ),
          ],
        ],
      );
    } else {
      valueWidget = Column(
        crossAxisAlignment:
            alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final service in services!)
            ServiceTimeLabel(
              label: service.label,
              startsAt: service.startsAt,
              timezone: timezone!,
              style: valueStyle,
            ),
        ],
      );
    }

    if (inTableRow) {
      // O rótulo na altura da primeira linha do valor, pela linha de base.
      return Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          labelText,
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: valueWidget,
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        labelText,
        const SizedBox(height: 2),
        valueWidget,
      ],
    );
  }
}

/// A manchete quando não há escala sua à frente.
///
/// **Não é um erro, e não pode parecer um.** Ficar de fora das próximas escalas
/// é o estado normal de metade da equipe em qualquer domingo. Por isso o bloco
/// continua sendo a manchete violeta, com a mesma presença — o que muda é a
/// frase — em vez de virar uma caixa cinza de "nada encontrado".
///
/// Duas situações, duas frases: **você** está livre, ou a **equipe** ainda não
/// marcou nada. Dizer "você está livre" a quem abre o app numa equipe sem
/// nenhuma escala seria responder à pergunta errada.
class NoScheduleCard extends StatelessWidget {
  const NoScheduleCard({
    super.key,
    required this.hasSchedules,
    required this.canManage,
  });

  /// A equipe tem escalas à frente — só não têm você.
  final bool hasSchedules;

  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final (icon, title, message) = hasSchedules
        ? (
            AppIcons.couch,
            'Você está livre por enquanto',
            'Não encontramos nenhuma participação sua nas próximas escalas.',
          )
        : (
            AppIcons.calendarCheck,
            'Nada marcado por enquanto',
            canManage
                ? 'Toque em Nova escala para criar a próxima, e a equipe já '
                    'vai saber onde entra.'
                : 'Quando a liderança criar uma escala, ela aparece aqui.',
          );

    final createFirst = !hasSchedules && canManage;

    return AppHeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MINHA PRÓXIMA ESCALA',
            style: AppTypography.eyebrow(context).copyWith(
              color: AppColors.onHeroVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Icon(icon, size: 32, color: AppColors.onHeroVariant),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: AppColors.onHero,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.onHeroVariant,
            ),
          ),
          // Sem "Criar escala" aqui: quem lidera já tem o botão Nova escala
          // na mesma tela, e com os Primeiros passos eram três portas para a
          // mesma ação (visto em 12/2026).
          if (!createFirst) ...[
            const SizedBox(height: AppSpacing.xl),
            Align(
              alignment: Alignment.centerRight,
              child: HeroActionButton(
                label: 'Ver agenda da equipe',
                // `go`, e não `push`: a agenda é uma aba, e empilhá-la
                // sobre a Home deixaria a barra inferior apontando para um
                // lugar e a tela mostrando outro.
                onPressed: () => context.go('/agenda'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Também neste dia: Culto das 18h · Vocal" — as outras escalas suas no mesmo
/// dia da manchete, uma por linha. Na equipe que escala por culto, quem serve
/// em dois cultos do domingo vê o domingo inteiro num lugar só.
class _AlsoThisDay extends StatelessWidget {
  const _AlsoThisDay({required this.entries});

  final List<({Event event, List<String> roles})> entries;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppColors.onHeroVariant,
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(
            AppIcons.plusCircle,
            size: 16,
            color: AppColors.onHeroVariant,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Também neste dia:'),
                for (final entry in entries) ...[
                  const TextSpan(text: '\n'),
                  ...serviceTimeSpans(
                    entry.event.displayServices,
                    entry.event.timezone.isEmpty
                        ? 'America/Sao_Paulo'
                        : entry.event.timezone,
                    style,
                  ),
                  for (final role in entry.roles) TextSpan(text: ' · $role'),
                ],
              ],
            ),
            style: style,
          ),
        ),
      ],
    );
  }
}
