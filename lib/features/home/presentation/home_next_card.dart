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
///
/// **Compacta** (12/2026): o cartão ocupava metade da tela do celular e
/// empurrava os atalhos para fora dela. Saíram os rótulos em colunas, o "E
/// depois" (está em Minhas escalas e na Agenda) e o "Ministrante: Você", que
/// repetia o selo "Ministra".
class MyNextScheduleCard extends StatelessWidget {
  const MyNextScheduleCard({
    super.key,
    required this.event,
    required this.positions,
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timezone =
        event.timezone.isEmpty ? 'America/Sao_Paulo' : event.timezone;
    final minister = event.minister;
    final rehearsal = _rehearsalText(event, timezone);
    final details = [
      if (rehearsal != null) rehearsal,
      // Quando é a própria pessoa, o selo "Ministra" já diz.
      if (minister != null && minister.membershipId != myMembershipId)
        '${minister.displayName} ministra',
    ].join(' · ');
    final pattern = {
      for (final name in positions) PositionVisuals.lineIcon(name),
    }.toList();
    final largeText = MediaQuery.textScalerOf(context).scale(10) > 13;

    // Sem o ano: a próxima escala é sempre a que vem, e em dezembro o "de
    // 2027" espremia a data.
    final date = Text(
      formatEventBadgeSemantics(event.startsAt, timezone),
      style: theme.textTheme.headlineMedium?.copyWith(
        color: AppColors.onHero,
      ),
    );
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.onHeroVariant,
    );
    // Cada culto inteiro: o que não couber desce com o seu ícone.
    final times = Wrap(
      spacing: AppSpacing.md,
      children: [
        for (final service in event.displayServices)
          ServiceTimeLabel(
            label: service.label,
            startsAt: service.startsAt,
            timezone: timezone,
            style: theme.textTheme.titleSmall?.copyWith(
              color: AppColors.onHero,
              fontWeight: FontWeight.w700,
              fontFeatures: AppTypography.tabular,
            ),
          ),
      ],
    );
    // Na largura toda: ao lado do "Confirmo", no celular de 360, o nome de
    // quem ministra partia em três linhas.
    final detailsText = Text(details, style: secondary);

    return AppHeroCard(
      onTap: () => context.push('/agenda/${event.id}'),
      patternIcons: pattern,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                size: 20,
                color: AppColors.onHeroVariant,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          // Numa linha só, encolhendo o pouco que faltar. Com a fonte do
          // celular aumentada ela quebra, para não desfazer o aumento.
          if (largeText)
            date
          else
            FittedBox(fit: BoxFit.scaleDown, child: date),
          if (event.hasTitle)
            Text(
              event.title!,
              style: secondary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          const SizedBox(height: AppSpacing.md),
          // Onde você entra, em lima: a cor de contraste da marca vai para o
          // que é só seu.
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final name in positions)
                PositionChip(name: name, compact: true),
            ],
          ),
          // O botão já traz folga em volta, da área de toque.
          SizedBox(height: needsAnswer ? AppSpacing.sm : AppSpacing.md),
          if (needsAnswer && largeText) ...[
            times,
            if (details.isNotEmpty) detailsText,
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: Alignment.centerRight,
              child: _ConfirmButton(eventId: event.id),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(child: times),
                if (needsAnswer) ...[
                  const SizedBox(width: AppSpacing.md),
                  _ConfirmButton(eventId: event.id),
                ],
              ],
            ),
            if (details.isNotEmpty) detailsText,
          ],
          if (sameDay.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            _AlsoThisDay(entries: sameDay),
          ],
        ],
      ),
    );
  }

  /// "Ensaio sábado, 19:30", ou "Ensaio no dia, 19:30". Nulo quando não há
  /// ensaio.
  ///
  /// A ausência de ensaio é dita na agenda ("Sem ensaio") porque lá a linha
  /// pertence à escala e quem a recebe precisa saber que não haverá. Aqui a
  /// pergunta é outra — "o que eu preciso fazer?" —, e uma linha para dizer
  /// que não há nada a fazer é espaço gasto.
  static String? _rehearsalText(Event event, String timezone) {
    final rehearsalAt = event.rehearsalAt;
    if (rehearsalAt == null) return null;

    final time = formatEventTime(rehearsalAt, timezone);
    if (isSameLocalDay(rehearsalAt, event.startsAt, timezone)) {
      return 'Ensaio no dia, $time';
    }
    final day = formatEventWeekdayName(rehearsalAt, timezone);
    return 'Ensaio $day, $time';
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
