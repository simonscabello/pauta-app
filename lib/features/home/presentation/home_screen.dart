import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/date/civil_date.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/push/push_service.dart';
import '../../../core/push/web_push_prompt.dart';
import '../../../core/responsive/adaptive_dialog.dart';
import '../../../core/responsive/app_breakpoints.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_skeleton.dart';
import '../../../shared/widgets/app_states.dart';
import '../../../shared/widgets/cache_stamp_banner.dart';
import '../../../shared/widgets/greeting_header.dart';
import '../../auth/application/auth_controller.dart';
import '../../event_reviews/data/event_review_repository.dart';
import '../../event_reviews/domain/event_review.dart';
import '../../events/data/agenda_provider.dart';
import '../../events/data/event_repository.dart';
import '../../events/presentation/agenda_event_tile.dart';
import '../../events/application/attendance_queue.dart';
import '../../events/domain/event_datetime.dart';
import '../../events/domain/event_models.dart';
import '../../notifications/data/notification_repository.dart';
import '../../notifications/presentation/notification_bell.dart';
import '../../onboarding/application/tour_controller.dart';
import '../../onboarding/data/onboarding_repository.dart';
import '../../onboarding/domain/member_tour.dart';
import '../../onboarding/domain/onboarding_models.dart';
import '../../onboarding/presentation/tour_target.dart';
import '../../songs/data/song_repository.dart';
import '../../unavailability/data/unavailability_repository.dart';
import '../domain/availability_shortcut.dart';
import '../../suggestions/data/suggestion_repository.dart';
import '../../team/data/team_repository.dart';
import '../../team/presentation/team_onboarding.dart';
import '../../update/presentation/app_update_banner.dart';
import '../domain/home_summary.dart';
import 'home_next_card.dart';
import '../../kudos/data/kudo_repository.dart';
import '../domain/learning_songs.dart';
import 'everything_sheet.dart';
import 'home_shortcuts.dart';
import 'team_setup_card.dart';

/// O relógio da Home — "HOJE" e "AMANHÃ" na manchete dependem dele.
///
/// Uma função, e não um `DateTime` como o `agendaNowProvider`: a Home fica
/// montada por dias com o app em segundo plano, e um valor guardado deixaria a
/// manchete dizendo "AMANHÃ" no próprio dia. Os testes o fixam; sem isso eles
/// dependiam da data em que rodavam.
final homeClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// A porta de entrada do app.
///
/// **Quatro perguntas, nesta ordem:** quando eu toco, o que preciso fazer
/// agora, o que vem depois, e por onde chego ao que uso toda semana. A agenda
/// responde a terceira muito bem e sempre respondeu a primeira pela metade — o
/// destaque dela é a próxima escala **da equipe**, e quem abre o app quer saber
/// da própria. É essa diferença que dá razão à Home; o resto ela pega
/// emprestado.
///
/// **Quase nada aqui é dado novo.** A tela observa exatamente o mesmo
/// `eventsProvider((teamId, 'upcoming'))` da agenda — mesma chave, mesma
/// resposta em cache — e a contagem de sugestões vem do provider que já
/// alimenta o selo da aba Equipe. Toda a leitura dessa lista mora em
/// [HomeSummary], fora do widget.
///
/// **A única exceção é o próximo evento da equipe**, que custa uma requisição
/// própria. Ela se paga porque a reunião de quinta não está em lugar nenhum do
/// que já vem: não é escala, e "o que vem por aí" sem ela responde pela
/// metade. Fora isso a regra continua de pé — se um bloco novo precisar de
/// mais dados agregados, o caminho é a API devolver o agregado, e não a tela
/// somar requisições.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _askedForNotifications = false;

  /// Pede a permissão de notificação **depois de a tela ter conteúdo**.
  ///
  /// Era da agenda, e mudou de lugar junto com a porta de entrada: quem abre o
  /// app agora cai aqui, e um integrante que nunca toca na aba Agenda jamais
  /// veria a pergunta. O próprio sistema lembra a resposta, então a guarda
  /// abaixo só evita repetir a chamada a cada reconstrução.
  void _maybeAskForNotifications({required bool onboardingSettled}) {
    // Com o tour na tela, ou ainda sem saber se ele vai aparecer, a pergunta
    // espera: o pedido do sistema por cima das boas-vindas faria a pessoa
    // decidir sobre avisos antes de saber o que o app avisa — e o tour tem uma
    // parada justamente para isso.
    if (!onboardingSettled) return;
    // No navegador o pedido precisa nascer de um toque: quem pergunta é o
    // cartão [WebPushPrompt], logo abaixo do cabeçalho.
    if (_askedForNotifications ||
        !PushService.isSupported ||
        PushService.permissionNeedsGesture) {
      return;
    }
    _askedForNotifications = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(pushServiceProvider).requestPermission());
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final teamId = ref.watch(activeTeamIdProvider);

    if (auth.teams.isEmpty || teamId == null) {
      return const TeamOnboarding();
    }

    // A equipe **ativa**, não `teams.first`: quem lidera numa equipe e apenas
    // participa de outra não pode ver "Nova escala" enquanto a equipe ativa é
    // a segunda. Mesma regra da agenda.
    final team = auth.teams.where((t) => t.teamId == teamId).firstOrNull ??
        auth.teams.first;
    final events = ref.watch(eventsProvider((teamId, 'upcoming')));

    // As boas-vindas são de todo mundo, mas o tour depende do papel na equipe
    // ativa: quem lidera vê **onde se monta** a equipe e a escala (o tour do
    // líder); quem é integrante, onde ver a sua escala. Quem já lidera e viu o
    // de integrante recebe o do líder uma vez.
    final leaderTour = team.canManage;
    final onboardingDue = ref.watch(
      leaderTour ? leaderOnboardingDueProvider : memberOnboardingDueProvider,
    );
    final tourActive =
        ref.watch(tourControllerProvider.select((tour) => tour.isActive));
    if (onboardingDue.valueOrNull == true && !tourActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(tourControllerProvider.notifier).offerWelcome(
                leaderTour ? OnboardingFlows.leader : OnboardingFlows.member,
              );
        }
      });
    }

    if (events.hasValue) {
      _maybeAskForNotifications(
        onboardingSettled: !onboardingDue.isLoading && !tourActive,
      );
    }

    // Largura da **janela**: o botão de criar escala muda de lugar (canto
    // inferior no celular, cabeçalho no monitor), e essa decisão é sobre o
    // formato da tela, não sobre o espaço que a lista recebeu.
    final wide = AppBreakpoints.of(context).isWide;

    // **Escala em outra equipe.** Quem serve em duas equipes abria na outra e
    // lia "Nada marcado por enquanto" — e concluía que não tinha sido
    // escalado. A próxima escala **sua** nas demais equipes vira um aviso com
    // a troca a um toque. Só para quem está em mais de uma equipe, e com a
    // mesma consulta que a agenda daquela equipe já faria.
    final minhaAqui = events.valueOrNull?.data
        .where(
          (e) => e.positionsForMembership(team.membershipId).isNotEmpty,
        )
        .firstOrNull;
    ({String teamId, String teamName, Event event})? outraEquipe;
    for (final outra in auth.teams) {
      if (outra.teamId == teamId) continue;
      final proxima = ref
          .watch(eventsProvider((outra.teamId, 'upcoming')))
          .valueOrNull
          ?.data
          .where(
            (e) => e.positionsForMembership(outra.membershipId).isNotEmpty,
          )
          .firstOrNull;
      if (proxima == null) continue;
      if (minhaAqui != null && !proxima.startsAt.isBefore(minhaAqui.startsAt)) {
        continue;
      }
      if (outraEquipe == null ||
          proxima.startsAt.isBefore(outraEquipe.event.startsAt)) {
        outraEquipe = (
          teamId: outra.teamId,
          teamName: outra.name,
          event: proxima,
        );
      }
    }

    return Scaffold(
      // O mesmo botão da agenda, no mesmo lugar: é a mesma ação, e vê-la mudar
      // de forma ao trocar de aba é o que faz duas telas parecerem de dois
      // apps. No monitor ele sobe para o cabeçalho, onde a ação principal
      // pertence quando existe mouse.
      floatingActionButton: team.canManage && !wide
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/agenda/novo'),
              icon: const Icon(AppIcons.plus),
              label: const Text('Nova escala'),
            )
          : null,
      body: SafeArea(
        bottom: false,
        child: AppContentWidth.wide(
          child: Column(
            children: [
              TabHeader(
                title: _greeting(auth.user?.firstName ?? ''),
                teamName: team.name,
                activeTeamId: teamId,
                showTeamSwitcher: !wide,
                trailing: [
                  const NotificationBell(),
                  if (team.canManage && wide)
                    FilledButton.icon(
                      onPressed: () => context.push('/agenda/novo'),
                      icon: const Icon(AppIcons.plus, size: 18),
                      label: const Text('Nova escala'),
                    ),
                ],
                teams: [
                  for (final item in auth.teams)
                    (id: item.teamId, name: item.name),
                ],
                onTeamChanged: (id) =>
                    ref.read(activeTeamIdProvider.notifier).select(id),
              ),
              const AppUpdateBanner(
                margin: EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  0,
                  AppSpacing.screenPadding,
                  AppSpacing.md,
                ),
              ),
              // Como o pedido do Android, espera as boas-vindas e o tour: a
              // pessoa decide sobre avisos depois de saber o que o app avisa.
              if (!onboardingDue.isLoading &&
                  onboardingDue.valueOrNull != true &&
                  !tourActive)
                const WebPushPrompt(
                  margin: EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    0,
                    AppSpacing.screenPadding,
                    AppSpacing.md,
                  ),
                ),
              if (outraEquipe case final outra?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    0,
                    AppSpacing.screenPadding,
                    AppSpacing.md,
                  ),
                  child: AppNotice(
                    tone: AppTone.primary,
                    icon: AppIcons.arrowsLeftRight,
                    title: minhaAqui == null
                        ? 'Você tem escala em ${outra.teamName}'
                        : 'Sua próxima escala é em ${outra.teamName}',
                    message: formatEventWeekdayDate(
                      outra.event.startsAt,
                      outra.event.timezone.isEmpty
                          ? 'America/Sao_Paulo'
                          : outra.event.timezone,
                    ),
                    action: TextButton(
                      onPressed: () => ref
                          .read(activeTeamIdProvider.notifier)
                          .select(outra.teamId),
                      child: Text('Ver em ${outra.teamName}'),
                    ),
                  ),
                ),
              Expanded(
                child: events.when(
                  // Esqueleto no formato do que vem — a manchete, os dois
                  // atalhos, as linhas —, e não a rodinha centralizada: a tela
                  // já mostra que é a Home enquanto carrega, e o conteúdo entra
                  // sem sacudir o layout.
                  loading: () => const _HomeSkeleton(),
                  error: (error, _) => AppErrorState(
                    message: error is ApiException
                        ? error.message
                        : 'Não foi possível carregar a sua próxima escala.',
                    onRetry: () => ref.invalidate(
                      eventsProvider((teamId, 'upcoming')),
                    ),
                  ),
                  data: (cached) => _HomeBody(
                    teamId: teamId,
                    membershipId: team.membershipId,
                    canManage: team.canManage,
                    now: ref.watch(homeClockProvider)(),
                    summary: HomeSummary.of(
                      cached.data,
                      pendingAttendance: {
                        for (final item
                            in ref.watch(attendanceQueueProvider).entries)
                          if (item.key.$2 == AttendanceKind.service &&
                              item.value.answer != null)
                            item.key.$1,
                      },
                      membershipId: team.membershipId,
                      canManage: team.canManage,
                      now: ref.watch(homeClockProvider)(),
                    ),
                    fromCache: cached.fromCache,
                    cachedAt: cached.cachedAt,
                    onRefresh: () {
                      // Os selos dos atalhos caem junto: puxar a Home para
                      // baixo é o gesto de "traga o que mudou".
                      if (team.canManage) {
                        ref.invalidate(openSuggestionCountProvider(teamId));
                      }
                      ref.invalidate(unreadNotificationsProvider);
                      ref.invalidate(myLearningSongsProvider);
                      ref.invalidate(myAvailabilityMonthProvider(teamId));
                      ref.invalidate(pendingReviewsProvider(teamId));
                      ref.invalidate(receivedKudosProvider(teamId));
                      return ref.refresh(
                        eventsProvider((teamId, 'upcoming')).future,
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _greeting(String name) {
  final greeting = greetingForHour(DateTime.now().hour);
  return name.isEmpty ? greeting : '$greeting, $name';
}

/// O corpo da Home: a manchete e, abaixo dela, só atalhos.
///
/// **A Home não lista nada.** Ela já teve avisos em lista, "Esta semana na
/// equipe", o próximo evento e quatro acessos rápidos, e a tela virou um
/// painel com tudo do mesmo peso. Agora cada assunto é um atalho, com no
/// máximo uma linha e um selo lima quando pede ação; a lista mora na tela que
/// o atalho abre.
///
/// **Dois grupos, sempre nesta ordem.** "Liderança" (só para quem lidera) com
/// o que pede providência, e "Minha participação", de todo mundo. Os atalhos
/// não trocam de lugar quando um número muda: a mão aprende onde está cada um.
class _HomeBody extends ConsumerWidget {
  const _HomeBody({
    required this.teamId,
    required this.membershipId,
    required this.canManage,
    required this.summary,
    required this.fromCache,
    required this.cachedAt,
    required this.onRefresh,
    required this.now,
  });

  final String teamId;
  final String membershipId;
  final bool canManage;
  final HomeSummary summary;
  final bool fromCache;
  final DateTime? cachedAt;
  final Future<void> Function() onRefresh;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myNext = summary.myNext;

    final hero = TourTarget(
      id: TourTargetIds.homeNext,
      child: myNext == null
          ? NoScheduleCard(
              hasSchedules: summary.hasSchedules,
              canManage: canManage,
            )
          : MyNextScheduleCard(
              event: myNext,
              positions: summary.myPositions,
              needsAnswer: summary.myNextNeedsAnswer,
              daysAway: summary.myNextDaysAway,
              sameDay: summary.mySameDay,
              myMembershipId: membershipId,
            ),
    );

    // Só quem pode responder uma sugestão vê a contagem: para quem apenas
    // sugere, um número que ele não resolve seria enfeite.
    final suggestions = canManage
        ? ref.watch(openSuggestionCountProvider(teamId)).valueOrNull ?? 0
        : 0;
    final learning = ref.watch(myLearningSongsProvider).valueOrNull;
    final learningCount = learning?.length;
    final availability = availabilityShortcut(
      ref.watch(myAvailabilityMonthProvider(teamId)).valueOrNull,
    );

    // Só as das últimas duas semanas: o acúmulo antigo fica na tela, mês a
    // mês, e não vira pendência.
    final reviews = canManage
        ? ref.watch(pendingReviewsProvider(teamId)).valueOrNull ??
            const <PendingReview>[]
        : const <PendingReview>[];
    // Os elogios que chegaram nos últimos 7 dias; a tela mostra os 30.
    final weekAgo = now.subtract(const Duration(days: 7));
    final kudosThisWeek = ref
            .watch(receivedKudosProvider(teamId))
            .valueOrNull
            ?.where((k) => k.createdAt.isAfter(weekAgo))
            .length ??
        0;
    final reviewsTimezone =
        ref.watch(teamProvider(teamId)).valueOrNull?.timezone ?? '';

    final leadership = canManage
        ? HomeShortcutGroup(
            title: 'Liderança',
            tiles: [
              _noticesTile(context, summary.notices),
              HomeShortcutTile(
                icon: AppIcons.notePencil,
                title: 'Rascunhos',
                subtitle: switch (summary.draftCount) {
                  0 => 'Nenhuma escala em rascunho',
                  1 => '1 escala que a equipe não vê',
                  final n => '$n escalas que a equipe não vê',
                },
                badge: summary.draftCount,
                badgeTone: ShortcutTone.primary,
                badgeSemantics: '${summary.draftCount} em rascunho',
                onTap: () => context.go('/agenda?filtro=rascunhos'),
              ),
              HomeShortcutTile(
                icon: AppIcons.lightbulb,
                title: 'Sugestões',
                subtitle: switch (suggestions) {
                  0 => 'Nada para responder',
                  1 => '1 para responder',
                  final n => '$n para responder',
                },
                badge: suggestions,
                badgeSemantics: '$suggestions para responder',
                onTap: () => context.push('/equipe/sugestoes'),
              ),
              HomeShortcutTile(
                icon: AppIcons.thermometer,
                title: 'Avaliar escalas',
                subtitle: switch (reviews.length) {
                  0 => 'Nada recente para avaliar',
                  1 => '1 para avaliar',
                  final n => '$n para avaliar',
                },
                badge: reviews.length,
                badgeTone: ShortcutTone.primary,
                badgeSemantics: '${reviews.length} para avaliar',
                onTap: () => context.push(
                  _reviewsRoute(reviews.firstOrNull, reviewsTimezone),
                ),
              ),
            ],
          )
        : null;

    final month = capitalizeMonth(DateFormat('MMMM', 'pt_BR').format(now));
    final mine = HomeShortcutGroup(
      title: 'Minha participação',
      tiles: [
        HomeShortcutTile(
          icon: AppIcons.calendarCheck,
          title: 'Minhas escalas',
          subtitle: switch (summary.myMonthCount) {
            0 => 'Nenhuma em ${month.toLowerCase()}',
            final n => '$n em ${month.toLowerCase()}',
          },
          badge: summary.myPendingAnswers,
          badgeSemantics: summary.myPendingAnswers == 1
              ? '1 escala para responder'
              : '${summary.myPendingAnswers} escalas para responder',
          onTap: () => showAdaptiveSheet<void>(
            context: context,
            useRootNavigator: true,
            builder: (_) => _MySchedulesSheet(
              events: summary.myUpcoming,
              membershipId: membershipId,
              canManage: canManage,
            ),
          ),
        ),
        TourTarget(
          id: TourTargetIds.homeAvailability,
          child: HomeShortcutTile(
            icon: AppIcons.calendarX,
            title: 'Minha disponibilidade',
            subtitle: availability.subtitle,
            dot: availability.invite,
            onTap: () => context.push('/disponibilidade'),
          ),
        ),
        HomeShortcutTile(
          icon: AppIcons.headphones,
          title: 'Músicas novas',
          subtitle: learningShortcutSubtitle(learning),
          badge: learningCount,
          badgeTone: ShortcutTone.primary,
          badgeSemantics: '$learningCount para estudar',
          onTap: () => showAdaptiveSheet<void>(
            context: context,
            useRootNavigator: true,
            builder: (_) => _LearningSheet(
              songs: learning ?? const [],
              activeTeamId: teamId,
            ),
          ),
        ),
        HomeShortcutTile(
          icon: AppIcons.handHeart,
          title: 'Elogios',
          subtitle: switch (kudosThisWeek) {
            0 => 'Nenhum novo esta semana',
            1 => 'Você recebeu 1 esta semana',
            final n => 'Você recebeu $n esta semana',
          },
          badge: kudosThisWeek,
          badgeTone: ShortcutTone.primary,
          badgeSemantics: kudosThisWeek == 1
              ? '1 elogio esta semana'
              : '$kudosThisWeek elogios esta semana',
          onTap: () => context.push('/inicio/elogios'),
        ),
        HomeShortcutTile(
          icon: AppIcons.squaresFour,
          title: 'Tudo no Pauta',
          subtitle: 'Todas as funções',
          highlighted: true,
          wide: true,
          onTap: () => showEverythingSheet(context),
        ),
      ],
    );

    // Só existe enquanto a equipe não está montada (ver o widget).
    final setup = canManage
        ? TourTarget(
            id: TourTargetIds.homeSetup,
            child: TeamSetupCard(
              teamId: teamId,
              hasSchedules: summary.hasSchedules,
            ),
          )
        : null;

    return Column(
      children: [
        if (fromCache && cachedAt != null)
          CacheStampBanner(cachedAt: cachedAt!),
        Expanded(
          // A largura de que o **corpo** dispõe, e não a da janela: dentro da
          // casca com barra lateral aberta sobram ~900px de 1200, e é esse o
          // número que decide se a manchete e os atalhos cabem lado a lado.
          child: LayoutBuilder(
            builder: (context, constraints) {
              final twoColumns = constraints.maxWidth >= 880;

              // Rolagem que monta tudo, e não `ListView`: a lista preguiçosa só
              // constrói o que está perto da tela, e o tour procurava "Minha
              // disponibilidade" fora do alcance. São poucos blocos.
              return RefreshIndicator(
                onRefresh: onRefresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    0,
                    AppSpacing.screenPadding,
                    // Espaço para o botão flutuante não cobrir o último item.
                    twoColumns ? AppSpacing.xxl : AppSpacing.fabClearance,
                  ),
                  child: twoColumns
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                // O que pede providência embaixo da
                                // manchete: empilhado na outra coluna, ele
                                // deixava meia tela vazia aqui.
                                children: [
                                  hero,
                                  if (setup != null) setup,
                                  if (leadership != null) ...[
                                    const SizedBox(height: AppSpacing.xl),
                                    leadership,
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xl),
                            Expanded(
                              flex: 2,
                              child: mine,
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            hero,
                            if (setup != null) setup,
                            const SizedBox(height: AppSpacing.xl),
                            if (leadership != null) ...[
                              leadership,
                              const SizedBox(height: AppSpacing.xl),
                            ],
                            mine,
                          ],
                        ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Abre no mês da mais recente; sem nenhuma, no mês atual.
  static String _reviewsRoute(PendingReview? latest, String timezone) {
    if (latest == null) return '/equipe/avaliacoes';
    final month = agendaMonthInTimezone(latest.startsAt, timezone);
    return '/equipe/avaliacoes?mes=${DateFormat('yyyy-MM').format(month)}';
  }

  /// "Avisos": o primeiro na linha, o total no selo. Com um aviso só, o toque
  /// vai direto aonde ele resolve; com mais, abre a lista.
  Widget _noticesTile(BuildContext context, List<HomeNotice> notices) {
    final first = notices.firstOrNull;
    final firstTitle = first == null ? null : noticeCopy(first).title;

    return HomeShortcutTile(
      icon: AppIcons.warningCircle,
      title: 'Avisos',
      tone: notices.isEmpty ? ShortcutTone.primary : ShortcutTone.action,
      // Só o primeiro: o selo já diz quantos são, e o "· e mais 2" era cortado.
      subtitle: firstTitle ?? 'Nada pendente',
      badge: notices.length,
      badgeSemantics: notices.length == 1
          ? '1 aviso'
          : '${notices.length} avisos',
      onTap: switch (notices.length) {
        0 => () {},
        1 => () => context.push(first!.route),
        _ => () => showAdaptiveSheet<void>(
              context: context,
              useRootNavigator: true,
              builder: (_) => _NoticesSheet(notices: notices),
            ),
      },
    );
  }
}

/// A lista dos avisos, aberta pelo atalho quando há mais de um.
class _NoticesSheet extends StatelessWidget {
  const _NoticesSheet({required this.notices});

  final List<HomeNotice> notices;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          0,
          AppSpacing.screenPadding,
          AppSpacing.lg,
        ),
        child: AppGroup(
          title: 'Avisos',
          children: [
            for (final notice in notices)
              Builder(
                builder: (context) {
                  final copy = noticeCopy(notice);
                  return AppGroupRow(
                    icon: copy.icon,
                    title: copy.title,
                    subtitle: copy.message,
                    onTap: () {
                      final router = GoRouter.of(context);
                      Navigator.of(context).pop();
                      router.push(notice.route);
                    },
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// As próximas escalas em que eu entro, abertas pelo atalho "Minhas escalas".
///
/// A mesma linha da agenda ([CompactScheduleTile]), com a data e a pílula em
/// lima. A agenda mostra o mês da equipe; aqui ficam só as suas, sem procurar.
class _MySchedulesSheet extends StatelessWidget {
  const _MySchedulesSheet({
    required this.events,
    required this.membershipId,
    required this.canManage,
  });

  final List<Event> events;
  final String membershipId;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          0,
          AppSpacing.screenPadding,
          AppSpacing.lg,
        ),
        child: events.isEmpty
            ? const AppNotice(
                message: 'Você não está em nenhuma escala por enquanto.',
              )
            : AppGroup(
                title: 'Minhas escalas',
                dividerIndent: AppGroup.textIndent,
                children: [
                  for (final event in events)
                    CompactScheduleTile(
                      event: event,
                      canManage: canManage,
                      membershipId: membershipId,
                      onTap: () {
                        final router = GoRouter.of(context);
                        Navigator.of(context).pop();
                        router.push('/agenda/${event.id}');
                      },
                    ),
                ],
              ),
      ),
    );
  }
}

/// As músicas novas de todas as equipes, abertas pelo atalho.
///
/// As da equipe ativa abrem a música; as das outras dizem de onde são (a
/// música abre trocando a equipe no cabeçalho).
class _LearningSheet extends StatelessWidget {
  const _LearningSheet({required this.songs, required this.activeTeamId});

  final List<MyLearningSong> songs;
  final String activeTeamId;

  @override
  Widget build(BuildContext context) {
    final severalTeams = songs.map((s) => s.teamId).toSet().length > 1;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          0,
          AppSpacing.screenPadding,
          AppSpacing.lg,
        ),
        child: songs.isEmpty
            ? const AppNotice(message: 'Nenhuma música nova agora.')
            : AppGroup(
                title: 'Músicas novas',
                children: [
                  for (final song in songs)
                    AppGroupRow(
                      icon: song.learning
                          ? AppIcons.headphones
                          : AppIcons.sparkle,
                      title: song.title,
                      subtitle: [
                        song.learning ? 'Em aprendizado' : 'Nova',
                        if (song.artist case final a? when a.isNotEmpty) a,
                        if (severalTeams || song.teamId != activeTeamId)
                          song.teamName,
                      ].join(' · '),
                      onTap: song.teamId == activeTeamId
                          ? () {
                              final router = GoRouter.of(context);
                              Navigator.of(context).pop();
                              router.push('/equipe/musicas/${song.songId}');
                            }
                          : null,
                    ),
                ],
              ),
      ),
    );
  }
}

/// A Home carregando, na forma que ela vai ter.
///
/// A manchete é um bloco alto; abaixo, os quatro atalhos em duas linhas de
/// dois. Um esqueleto genérico prometeria outra tela — e a promessa
/// quebrada é o que faz o conteúdo "pular" quando chega.
class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ExcludeSemantics(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          0,
          AppSpacing.screenPadding,
          AppSpacing.xxl,
        ),
        children: [
          Container(
            height: 250,
            decoration: BoxDecoration(
              color: AppColors.disabledFill(scheme),
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          for (var row = 0; row < 2; row++) ...[
            if (row > 0) const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                for (var i = 0; i < 2; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.md),
                  const Expanded(
                    child: AppSkeleton(height: 92, radius: AppSpacing.radiusLg),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

String _capitalize(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

/// A frase de cada aviso. Mora aqui, e não no domínio: é onde vivem os
/// formatadores de data.
({IconData icon, String title, String message}) noticeCopy(HomeNotice notice) {
  final event = notice.event;
  final timezone = event == null || event.timezone.isEmpty
      ? 'America/Sao_Paulo'
      : event.timezone;

  // "dom 18/10" — e, na equipe que escala por culto, "dom 18/10 · Noite
  // 19:00": o domingo tem várias escalas, e o aviso diz de qual fala.
  String quando(Event e) {
    final data = formatEventShortDate(e.startsAt, timezone);
    return e.serviceTag == null ? data : '$data · ${e.serviceTag}';
  }

  return switch (notice.kind) {
    HomeNoticeKind.unavailableAssigned => (
        icon: AppIcons.calendarX,
        title: notice.count > 1
            ? '${notice.person!.displayName} e mais ${notice.count - 1} não '
                'podem ${quando(event!)}'
            : '${notice.person!.displayName} não pode '
                '${quando(event!)}',
        message: [
          if (event.rolesPhraseFor(notice.person!.membershipId)
              case final funcoes?)
            '${_capitalize(funcoes)}.',
          'Toque para substituir.',
        ].join(' '),
      ),
    HomeNoticeKind.presenceDeclined => (
        icon: AppIcons.calendarX,
        title: notice.count > 1
            ? '${notice.count} responderam que não podem ${quando(event!)}'
            : '${event!.declined.first.name} respondeu que não pode '
                '${quando(event)}',
        message: event.coverOffers.isEmpty
            ? 'Toque para substituir.'
            : 'Já há quem se ofereceu para cobrir. Toque para aprovar.',
      ),
    HomeNoticeKind.setlistMissing => (
        icon: AppIcons.playlist,
        title: 'Músicas a definir',
        message: '${quando(event!)} '
            'já foi publicada e a equipe espera o repertório para ensaiar.',
      ),
    HomeNoticeKind.unstaffedSchedule => (
        icon: AppIcons.userPlus,
        title: 'Ninguém escalado ainda',
        message: '${quando(event!)} '
            'está sem equipe.',
      ),
  };
}
