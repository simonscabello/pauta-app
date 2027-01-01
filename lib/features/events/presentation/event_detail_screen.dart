import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/feature_flags.dart';
import '../../../core/metronome/metronome.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/responsive/adaptive_dialog.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../onboarding/domain/member_tour.dart';
import '../../onboarding/presentation/tour_target.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_badge.dart';
import '../../../shared/widgets/app_bottom_action_bar.dart';
import '../../../shared/widgets/app_button_styles.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_detail_header.dart';
import '../../../shared/widgets/app_fact_list.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_menu_item.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_options_sheet.dart';
import '../../../shared/widgets/app_states.dart';
import '../../../shared/widgets/app_submit_button.dart';
import '../../../shared/widgets/cache_stamp_banner.dart';
import '../../../shared/widgets/open_link.dart';
import '../../../shared/widgets/position_icon.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/share_action.dart';
import '../../../shared/widgets/unavailable_badge.dart';
import '../../../shared/widgets/you_highlight.dart';
import '../../event_reviews/data/event_review_repository.dart';
import '../../kudos/presentation/event_kudos_section.dart';
import '../../auth/application/auth_controller.dart';
import '../../metronome/presentation/event_click_screen.dart';
import '../../songs/presentation/lyrics_reader.dart';
import '../application/attendance_queue.dart';
import '../data/agenda_provider.dart';
import '../data/event_repository.dart';
import '../domain/event_datetime.dart';
import '../domain/event_models.dart';
import '../domain/listen_playlist.dart';
import '../domain/schedule_share_text.dart';
import '../domain/setlist_blocks.dart';
import '../domain/setlist_duration.dart';
import '../../suggestions/presentation/suggest_song_sheet.dart';
import '../../unavailability/domain/unavailability_models.dart';
import 'attendance_notice.dart';
import 'duplicate_event_dialog.dart';
import 'event_offline_status_row.dart';
import 'event_song_sheet.dart';
import 'schedule_calendar_action.dart';
import 'service_period.dart';

class EventDetailScreen extends ConsumerWidget {
  const EventDetailScreen({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventAsync = ref.watch(eventProvider(eventId));
    final teams = ref.watch(authControllerProvider).teams;

    return eventAsync.when(
      loading: () => const Scaffold(body: AppLoading()),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: const Text('Escala')),
        body: Column(
          children: [
            AttendanceErrors(eventId),
            Expanded(
              child: AppErrorState(
                message: error is ApiException
                    ? error.message
                    : 'Não foi possível carregar a escala.',
                onRetry: () => ref.invalidate(eventProvider(eventId)),
              ),
            ),
          ],
        ),
      ),
      data: (cached) {
        final event = cached.data;
        // Permissao e identidade vem da equipe DO CULTO, nao da primeira da
        // lista: quem participa de mais de uma equipe veria o menu de lider
        // num culto onde e apenas membro.
        final myTeam = teams.where((t) => t.teamId == event.teamId).firstOrNull;
        final myMembershipId = myTeam?.membershipId;
        final canManage = myTeam?.canManage ?? false;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Escala'),
            actions: [
              // Para todos os papéis: quem toca é quem mais precisa do
              // lembrete do próprio calendário.
              if (!event.isDraft)
                IconButton(
                  tooltip: 'Adicionar ao calendário',
                  onPressed: () => addScheduleToCalendar(context, event),
                  icon: const Icon(AppIcons.calendarCheck),
                ),
              if (!event.isDraft)
                IconButton(
                  tooltip: 'Compartilhar escala',
                  onPressed: () =>
                      shareText(context, buildScheduleShareText(event)),
                  icon: const Icon(AppIcons.shareNetwork),
                ),
              if (canManage)
                PopupMenuButton<String>(
                  tooltip: 'Mais opções desta escala',
                  onSelected: (value) async {
                    switch (value) {
                      case 'edit':
                        context.push('/agenda/${event.id}/editar');
                      case 'duplicate':
                        await showDuplicateEventDialog(
                          context: context,
                          ref: ref,
                          source: event,
                        );
                      case 'public-link':
                        await _openPublicLink(context, ref, event);
                      case 'unpublish':
                        await _confirmUnpublish(context, ref, event);
                      case 'delete':
                        await _confirmDelete(context, ref, event);
                    }
                  },
                  // Sem "Escalar equipe": a ação está no bloco da equipe, no
                  // lugar onde a falta é percebida, e repeti-la aqui era a
                  // mesma porta em dois cantos.
                  itemBuilder: (menuContext) => [
                    appMenuItem(
                      value: 'edit',
                      icon: AppIcons.pencilSimple,
                      label: 'Editar dia e horários',
                    ),
                    if (FeatureFlags.duplicateSchedule)
                      appMenuItem(
                        value: 'duplicate',
                        icon: AppIcons.copy,
                        label: 'Duplicar escala',
                      ),
                    if (!event.isDraft)
                      appMenuItem(
                        value: 'public-link',
                        icon: AppIcons.link,
                        label: 'Link público',
                      ),
                    if (!event.isDraft)
                      appMenuItem(
                        value: 'unpublish',
                        icon: AppIcons.notePencil,
                        label: 'Voltar a rascunho',
                      ),
                    // Em vermelho: é a única opção destrutiva do menu.
                    appMenuItem(
                      value: 'delete',
                      icon: AppIcons.trash,
                      label: 'Excluir escala',
                      destructive: true,
                    ),
                  ],
                ),
            ],
          ),
          // Sem `SafeArea` o fim da lista ficava embaixo dos botoes de
          // navegacao do Android. Esta tela nao tem barra inferior propria,
          // entao ninguem estava consumindo o recuo do sistema.
          body: SafeArea(
            top: false,
            child: AppContentWidth.reading(
              child: RefreshIndicator(
                onRefresh: () => ref.refresh(eventProvider(eventId).future),
                child: _EventDetailBody(
                  event: event,
                  myMembershipId: myMembershipId,
                  canManage: canManage,
                  fromCache: cached.fromCache,
                  cachedAt: cached.cachedAt,
                ),
              ),
            ),
          ),
          bottomNavigationBar:
              canManage && event.isDraft ? _PublishBar(event: event) : null,
        );
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Event event,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Excluir escala?',
      message: 'A escala de ${event.describe()} será removida para toda a '
          'equipe. Não dá para desfazer.',
      confirmLabel: 'Excluir',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(eventRepositoryProvider).remove(event.id);
      invalidateAgendaSchedules(ref, event.teamId);
      ref.invalidate(eventProvider(event.id));
      if (context.mounted) {
        context.pop();
        showAppSnackBar(context, 'Escala excluída.', tone: AppTone.success);
      }
    } on ApiException catch (error) {
      if (!context.mounted) return;
      showAppSnackBar(context, error.message, tone: AppTone.danger);
    }
  }

  /// O link que abre a escala no navegador de quem não tem o Pauta
  /// (convidado, pastor, quem imprime). Mostra o mesmo texto do Compartilhar.
  Future<void> _openPublicLink(
    BuildContext context,
    WidgetRef ref,
    Event event,
  ) async {
    final repo = ref.read(eventRepositoryProvider);
    final String url;
    bool showNames;
    try {
      (:url, :showNames) = await repo.publicLink(event.id);
    } on ApiException catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, error.message, tone: AppTone.danger);
      }
      return;
    }
    if (!context.mounted) return;
    await showAdaptiveSheet<void>(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          0,
          AppSpacing.screenPadding,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Link público',
              style: Theme.of(sheetContext).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Quem abrir o link vê esta escala no navegador, sem entrar no '
              'Pauta: quem serve, os horários e as músicas. Dá para imprimir. '
              'O link para de abrir uma semana depois do culto.',
            ),
            const SizedBox(height: AppSpacing.md),
            SelectableText(url),
            StatefulBuilder(
              builder: (context, setState) => SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Mostrar quem serve'),
                subtitle: const Text(
                  'Desligado, a página traz só os horários e as músicas.',
                ),
                value: showNames,
                onChanged: (value) async {
                  setState(() => showNames = value);
                  try {
                    await repo.publicLink(event.id, showNames: value);
                  } on ApiException catch (error) {
                    if (!context.mounted) return;
                    setState(() => showNames = !value);
                    showAppSnackBar(
                      context,
                      error.message,
                      tone: AppTone.danger,
                    );
                  }
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton.icon(
              onPressed: () => shareText(
                sheetContext,
                url,
                copiedMessage: 'Link copiado. É só colar onde quiser.',
              ),
              icon: const Icon(AppIcons.shareNetwork, size: 18),
              label: const Text('Compartilhar link'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () async {
                try {
                  await repo.revokePublicLink(event.id);
                } on ApiException catch (error) {
                  if (sheetContext.mounted) {
                    showAppSnackBar(
                      sheetContext,
                      error.message,
                      tone: AppTone.danger,
                    );
                  }
                  return;
                }
                if (!sheetContext.mounted) return;
                Navigator.pop(sheetContext);
                showAppSnackBar(context, 'Link desativado.');
              },
              child: const Text('Desativar link'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmUnpublish(
    BuildContext context,
    WidgetRef ref,
    Event event,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Voltar a rascunho?',
      message: 'A equipe deixa de ver esta escala até você publicá-la de novo.',
      confirmLabel: 'Voltar a rascunho',
    );
    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(eventRepositoryProvider).unpublish(event.id);
      ref.invalidate(eventProvider(event.id));
      invalidateAgendaSchedules(ref, event.teamId);
      if (context.mounted) {
        showAppSnackBar(
          context,
          'A escala voltou a ser rascunho.',
          tone: AppTone.warning,
        );
      }
    } on ApiException catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, error.message, tone: AppTone.danger);
      }
    }
  }
}

class _PublishBar extends ConsumerStatefulWidget {
  const _PublishBar({required this.event});

  final Event event;

  @override
  ConsumerState<_PublishBar> createState() => _PublishBarState();
}

class _PublishBarState extends ConsumerState<_PublishBar> {
  bool _publishing = false;

  /// Ver [kArrivalTapShield]: o fim da criação desemboca aqui, e o "Salvar e
  /// ver a escala" da tela anterior ficava exatamente sobre o "Publicar".
  final DateTime _montadaEm = DateTime.now();

  Future<void> _publish() async {
    if (DateTime.now().difference(_montadaEm) < kArrivalTapShield) return;
    // A barra some ao publicar (a escala deixa de ser rascunho), e o toque em
    // "Compartilhar" chega depois disso: a ação usa o contexto de quem mostra
    // o aviso, que continua de pé.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _publishing = true);
    try {
      await ref.read(eventRepositoryProvider).publish(widget.event.id);
      ref.invalidate(eventProvider(widget.event.id));
      invalidateAgendaSchedules(ref, widget.event.teamId);
      if (mounted) {
        showAppSnackBar(
          context,
          // Publicar sem repertório é caminho normal, e não descuido: a
          // confirmação diz o que a equipe recebeu e o que ainda vem. No modo
          // "na hora" `hasNoSongs` é falso de propósito -- não vem nada
          // depois, e prometer músicas seria desdizer o que a própria pessoa
          // acabou de escolher.
          widget.event.hasNoSongs
              ? 'Escala publicada. A equipe já sabe quem está escalado; '
                  'as músicas você escolhe depois.'
              : 'Escala publicada para a equipe.',
          tone: AppTone.success,
          // O passo seguinte natural: agora sim o ícone de compartilhar
          // existe, e o texto pode ir para o grupo.
          action: SnackBarAction(
            label: 'Compartilhar',
            onPressed: () => shareText(
              messenger.context,
              buildScheduleShareText(widget.event),
            ),
          ),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.message, tone: AppTone.danger);
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  /// O que a barra diz acima do botão.
  ///
  /// Repertório em aberto não é mais pendência de publicação, e a frase
  /// precisa dizer as duas coisas de uma vez: **dá** para publicar, e as
  /// músicas ainda não estão lá. Dizer só "pronta" esconderia da liderança
  /// o que ela mesma vai precisar terminar.
  String _resumo(List<String> blockers) {
    if (blockers.isNotEmpty) return 'Falta ${blockers.join(' e ')}';

    // `servicesWithoutSongs` já vem vazio no modo "na hora": a barra diz
    // "pronta" porque a escala **está** pronta -- não falta nada que alguém
    // ainda vá fazer.
    final semRepertorio = widget.event.servicesWithoutSongs;
    if (semRepertorio.isEmpty) return 'Pronta para a equipe';
    if (widget.event.hasNoSongs) {
      return 'Dá para publicar; as músicas podem vir depois';
    }
    return 'Dá para publicar; falta o repertório '
        'de ${semRepertorio.join(' e ')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final blockers = widget.event.publicationBlockers;

    return AppBottomActionBar(
      sideBySideFrom: 0,
      leading: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppBadge(label: 'Rascunho', tone: AppTone.warning),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _resumo(blockers),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      action: FilledButton(
        onPressed: _publishing ? null : _publish,
        child: _publishing
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Publicar'),
      ),
    );
  }
}

class _EventDetailBody extends ConsumerWidget {
  const _EventDetailBody({
    required this.event,
    required this.myMembershipId,
    required this.canManage,
    required this.fromCache,
    required this.cachedAt,
  });

  final Event event;
  final String? myMembershipId;
  final bool canManage;
  final bool fromCache;
  final DateTime? cachedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timezone =
        event.timezone.isEmpty ? 'America/Sao_Paulo' : event.timezone;
    final youPositions = event.personalRolesFor(myMembershipId);
    // Resposta "sim" já enviada vira selo no cartão de fatos; a pergunta, o
    // "não posso" e a resposta na fila continuam como faixa, porque pedem
    // atenção.
    final queued = ref.watch(attendanceQueueProvider);
    bool settledYes(AttendanceKind kind, bool? answer) =>
        answer == true && queued[(event.id, kind)]?.answer == null;
    final serviceConfirmed = event.acceptsConfirmation &&
        youPositions.isNotEmpty &&
        settledYes(
          AttendanceKind.service,
          event.confirmations[myMembershipId],
        );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        if (fromCache && cachedAt != null)
          CacheStampBanner(cachedAt: cachedAt!),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            AppSpacing.lg,
            AppSpacing.screenPadding,
            AppSpacing.xxxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // A identidade da escala — data, título, horários, "você" — no
              // mesmo cartão de manchete da agenda. As duas telas mostram a
              // mesma coisa e precisam mostrá-la igual: abrir a escala não deve
              // reapresentar o que a agenda já disse, num formato diferente.
              _EventHeader(
                event: event,
                timezone: timezone,
                youPositions: youPositions,
                serviceConfirmed: serviceConfirmed,
              ),
              const SizedBox(height: AppSpacing.xl),
              // Depois do culto, para quem lidera e ainda não avaliou: logo
              // abaixo do cabeçalho, porque é o que resta fazer nesta escala.
              if (canManage && !event.isDraft && !event.acceptsConfirmation)
                _ReviewBand(event: event),
              // **Conflito antes de tudo.** A faixa ficava abaixo das músicas,
              // no meio da página, e mandava procurar "Editar" na equipe; agora
              // é a primeira coisa depois do cabeçalho, com a ação na própria
              // faixa.
              if (event.warnings.unavailableAssigned.isNotEmpty) ...[
                _UnavailableWarningBand(
                  event: event,
                  people: event.warnings.unavailableAssigned,
                  canManage: canManage,
                  myMembershipId: myMembershipId,
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
              AttendanceErrors(event.id),
              if (event.acceptsConfirmation &&
                  youPositions.isNotEmpty &&
                  !serviceConfirmed) ...[
                _PresenceBand(
                  event: event,
                  answer: event.confirmations[myMembershipId],
                  myId: myMembershipId,
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
              if (event.acceptsConfirmation)
                for (final p in event.declined)
                  // Quem lidera decide a troca; quem está fora da escala pode
                  // se oferecer. Quem recusou e os colegas escalados já têm a
                  // informação na lista.
                  if (canManage
                      ? event.coverOffers.containsKey(p.id) ||
                          !event.warnings.unavailableAssigned
                              .any((u) => u.membershipId == p.id)
                      : youPositions.isEmpty &&
                          (event.coverOffers[p.id]?.id ?? myMembershipId) ==
                              myMembershipId) ...[
                    _DeclinedBand(event: event, person: p, canManage: canManage),
                    const SizedBox(height: AppSpacing.xl),
                  ],
              _EventNotes(event: event),
              // **O repertório vem antes da equipe.** É o que traz o músico a
              // esta tela — a cifra, o tom, a ordem —, e atrás da manchete e
              // da lista de nomes ele começava fora da tela. "Onde eu entro"
              // já está respondido na lista de fatos do topo.
              TourTarget(
                id: TourTargetIds.eventSongs,
                child: _SongsSection(
                  event: event,
                  canEdit: event.songsEditableBy(
                    canManage: canManage,
                    membershipId: myMembershipId,
                  ),
                  ministering: !canManage &&
                      myMembershipId != null &&
                      event.minister?.membershipId == myMembershipId,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              _TeamSection(
                event: event,
                canManage: canManage,
                myMembershipId: myMembershipId,
              ),
              const SizedBox(height: AppSpacing.xl),
              // Depois do culto: elogios entre quem serviu
              // (docs/produto/elogios.md). Some sozinha quando não há o que
              // mostrar.
              if (!event.isDraft && !event.acceptsConfirmation)
                EventKudosSection(event: event),
              // As portas do fim, numa lista como as do resto do app (até
              // 12/2026 eram dois textos soltos, que só respondiam em cima da
              // palavra).
              AppGroup(
                children: [
                  // Só a liderança, e só depois do culto: a avaliação é de quem
                  // lidera (docs/produto/avaliacoes.md).
                  if (canManage && !event.isDraft && !event.acceptsConfirmation)
                    AppGroupRow(
                      icon: AppIcons.thermometer,
                      title: 'Avaliação da escala',
                      onTap: () =>
                          context.push('/agenda/${event.id}/avaliacao'),
                    ),
                  // Para a equipe inteira, e não dentro do menu de quem lidera:
                  // "quem me tirou da escala?" é pergunta de quem foi tirado.
                  AppGroupRow(
                    icon: AppIcons.clockCounterClockwise,
                    title: 'Histórico de alterações',
                    onTap: () =>
                        context.push('/agenda/${event.id}/historico'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Como foi a escala?": aparece enquanto a escala está entre as que esperam
/// a minha avaliação (publicada, dos últimos 14 dias). Some sozinha depois de
/// avaliar; a avaliação continua no fim da tela.
class _ReviewBand extends ConsumerWidget {
  const _ReviewBand({required this.event});

  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingReviewsProvider(event.teamId)).valueOrNull;
    if (pending == null || !pending.any((p) => p.eventId == event.id)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: AppNotice(
        tone: AppTone.primary,
        icon: AppIcons.thermometer,
        title: 'Como foi a escala?',
        message: 'A sua nota pesa nos Sugeridos e no Copiloto de Escalas.',
        action: FilledButton(
          style: AppButtonStyles.compact,
          onPressed: () => context.push('/agenda/${event.id}/avaliacao'),
          child: const Text('Avaliar escala'),
        ),
      ),
    );
  }
}

/// O cabeçalho da escala: a data, e a faixa com o que se pergunta primeiro.
///
/// **No modelo da tela da música, e não da manchete da Home.** A escala abria
/// com o mesmo cartão violeta da Home — quem tocava na manchete de lá chegava
/// numa tela que repetia a manchete. A justificativa era a continuidade com a
/// manchete da agenda, que deixou de existir quando a agenda virou calendário.
///
/// A data é o título; o nome especial ("Páscoa") e o local ficam embaixo; e a
/// lista de fatos responde, na ordem, **quando é o culto, quando é o ensaio e
/// onde você entra** — a frase "Domingo 09h, você, guitarra, ensaio sábado 19h"
/// que é a razão de o app existir. Sem você na escala, a coluna não existe.
class _EventHeader extends ConsumerWidget {
  const _EventHeader({
    required this.event,
    required this.timezone,
    required this.youPositions,
    this.serviceConfirmed = false,
  });

  final Event event;
  final String timezone;
  final List<String> youPositions;

  /// Você confirmou o culto: selo na linha dos cultos, e tocar muda.
  final bool serviceConfirmed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final hasLocation = event.location?.isNotEmpty ?? false;
    final services = event.displayServices;
    final rehearsalAt = event.rehearsalAt;

    final valueStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );

    // Um cartão só (12/2026): a data, a sua resposta e, abaixo do fio, os
    // fatos. Eram dois cartões, e o "Confirmado" ia escondido na linha dos
    // cultos.
    return AppFactList(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppDetailHeader(
            title: formatEventWeekdayDate(event.startsAt, timezone),
            lines: [
              if (event.hasTitle)
                Text(
                  event.title!,
                  style: theme.textTheme.titleMedium?.copyWith(color: muted),
                ),
              // Fora de etiqueta: um endereço longo tem a largura toda e corta
              // com "…" em vez de estourar.
              if (hasLocation)
                DetailMetaLine(
                  icon: AppIcons.mapPin,
                  text: event.location!,
                  maxLines: 1,
                ),
            ],
          ),
          if (serviceConfirmed) ...[
            const SizedBox(height: AppSpacing.sm),
            InkWell(
              onTap: () => changeServiceAnswer(context, ref, event),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: FactStatusBadge(label: 'Confirmado', tappable: true),
              ),
            ),
          ],
        ],
      ),
      facts: [
        AppFact(
          icon: AppIcons.church,
          label: services.length > 1 ? 'Cultos' : 'Culto',
          value: [
            for (final service in services)
              serviceNameAndTime(service.label, service.startsAt, timezone),
            if (services.isEmpty) formatEventTime(event.startsAt, timezone),
          ].join('\n'),
          // Um culto por linha, com sol ou lua: comparar 08:30 com 19:00 é de
          // relance, e o ícone diz o que "Manhã" e "Noite" diziam.
          valueChild: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final service in services)
                ServiceTimeLabel(
                  label: service.label,
                  startsAt: service.startsAt,
                  timezone: timezone,
                  style: valueStyle,
                ),
              if (services.isEmpty)
                ServiceTimeLabel(
                  label: '',
                  startsAt: event.startsAt,
                  timezone: timezone,
                  style: valueStyle,
                ),
            ],
          ),
        ),
        AppFact(
          icon: AppIcons.clock,
          label: 'Ensaio',
          value: rehearsalAt == null
              ? 'Sem ensaio'
              : formatRehearsalTime(
                  rehearsalAt,
                  event.startsAt,
                  timezone,
                  fullWeekday: true,
                ),
        ),
        if (youPositions.isNotEmpty)
          AppFact(
            icon: AppIcons.musicNotes,
            label: youPositions.length > 1 ? 'Funções' : 'Função',
            value: youPositions.join(' · '),
            // Os selos lima da Início: a cor do que é seu. Lado a lado, e o
            // que não cabe desce, alinhado à direita.
            valueChild: Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final name in youPositions) PositionChip(name: name),
              ],
            ),
          ),
      ],
    );
  }
}

/// Paleta de roupas e observações do líder.
///
/// Saíram do cartão de identidade e viraram um bloco próprio: são recados sobre
/// a escala, não o que a escala **é**. Só aparecem quando existem.
///
/// A paleta vem rotulada ("Roupas: preto e dourado"). Só o ícone de paleta ao
/// lado do texto deixava a linha ambígua -- podia ser tema visual da escala,
/// e o que ela diz é como a equipe combinou de se vestir.
class _EventNotes extends StatelessWidget {
  const _EventNotes({required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    final hasPalette = event.colorPalette?.isNotEmpty ?? false;
    final hasNotes = event.notes?.isNotEmpty ?? false;
    final hasRehearsal = event.rehearsalNotes?.isNotEmpty ?? false;
    if (!hasPalette && !hasNotes && !hasRehearsal) {
      return const SizedBox.shrink();
    }
    final notesStyle = Theme.of(context).textTheme.bodyMedium;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasPalette)
              DetailMetaLine(
                style: notesStyle,
                icon: AppIcons.palette,
                text: 'Roupas: ${event.colorPalette}',
                maxLines: 2,
              ),
            if (hasPalette && hasNotes) const SizedBox(height: AppSpacing.sm),
            if (hasNotes)
              DetailMetaLine(
                style: notesStyle,
                icon: AppIcons.note,
                text: event.notes!,
                maxLines: 4,
              ),
            if (hasRehearsal && (hasPalette || hasNotes))
              const SizedBox(height: AppSpacing.sm),
            if (hasRehearsal)
              DetailMetaLine(
                style: notesStyle,
                icon: AppIcons.listChecks,
                text: 'Pauta do ensaio: ${event.rehearsalNotes}',
                maxLines: 12,
              ),
          ],
        ),
      ),
    );
  }
}

/// Destaque "onde eu apareço" — visível sem rolar.
///
/// Continua existindo como widget nomeado porque é o contrato do teste da
/// Etapa 5; a aparência agora vem do [YouHighlight] compartilhado, para o
/// destaque ser idêntico aqui e na agenda.
class YouAssignmentBanner extends StatelessWidget {
  const YouAssignmentBanner({super.key, required this.positionNames});

  final List<String> positionNames;

  @override
  Widget build(BuildContext context) =>
      YouHighlight(positionNames: positionNames);
}

/// Responde à presença no culto. "Imprevisto" pergunta antes: avisa
/// quem lidera. É exceção, e não a outra metade de uma escolha: a escala já é
/// montada com a indisponibilidade de cada um (decisão de 04/12/2026).
Future<void> respondToService(
  BuildContext context,
  WidgetRef ref,
  String eventId,
  bool confirmed,
) async {
  final queue = ref.read(attendanceQueueProvider.notifier);
  if (!confirmed) {
    final ok = await showConfirmDialog(
      context,
      title: 'Avisar que surgiu um imprevisto?',
      message: 'Quem lidera recebe o aviso e procura alguém no seu lugar. '
          'Você continua na escala até ser substituído.',
      confirmLabel: 'Avisar a liderança',
      cancelLabel: 'Voltar',
    );
    if (!ok || !context.mounted) return;
  }
  try {
    await queue.submit((eventId, AttendanceKind.service), confirmed);
  } on ApiException catch (error) {
    if (context.mounted) {
      showAppSnackBar(context, error.message, tone: AppTone.danger);
    }
  }
}

/// A linha "Confirmado" do cartão de fatos: a folha deixa mudar de ideia.
Future<void> changeServiceAnswer(
  BuildContext context,
  WidgetRef ref,
  Event event,
) async {
  final choice = await showAppOptionsSheet<bool>(
    context: context,
    title: 'Sua presença no culto',
    selected: true,
    options: const [
      AppOption(value: true, label: 'Confirmo', icon: AppIcons.check),
      AppOption(
        value: false,
        label: 'Imprevisto',
        icon: AppIcons.calendarX,
      ),
    ],
  );
  if (choice == null || choice.value || !context.mounted) return;
  await respondToService(context, ref, event.id, false);
}

/// A pergunta a quem está escalado: você vem?
///
/// Logo abaixo da manchete, porque é a única coisa que a escala pede de quem
/// a abre. Depois da resposta vira uma linha que deixa mudar de ideia.
class _PresenceBand extends ConsumerStatefulWidget {
  const _PresenceBand({
    required this.event,
    required this.answer,
    required this.myId,
  });

  final Event event;
  final String? myId;

  /// `true` confirmou, `false` não pode, nulo ainda não respondeu.
  final bool? answer;

  @override
  ConsumerState<_PresenceBand> createState() => _PresenceBandState();
}

class _PresenceBandState extends ConsumerState<_PresenceBand> {
  bool _sending = false;

  Future<void> _respond(bool confirmed) async {
    setState(() => _sending = true);
    try {
      await respondToService(context, ref, widget.event.id, confirmed);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onTap = _sending ? null : _respond;
    final key = (widget.event.id, AttendanceKind.service);
    final entry =
        ref.watch(attendanceQueueProvider.select((items) => items[key]));
    if (entry?.answer case final answer?) {
      return PendingAttendanceNotice(
        attendanceKey: key,
        entry: entry!,
        onChange: onTap == null ? null : () => onTap(!answer),
      );
    }
    return switch (widget.answer) {
      null => AppNotice(
          tone: AppTone.primary,
          icon: AppIcons.userCheck,
          title: 'Você confirma presença?',
          // O imprevisto ao lado, como botão de texto: é exceção, e não a
          // outra metade de uma escolha. Lado a lado o aviso fica mais baixo
          // (por isso "Imprevisto", e não "Surgiu um imprevisto", que só
          // cabia acima de 400px); com letra grande, ele desce.
          action: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              // Cheio: é a resposta esperada. O tonal sumia no fundo do aviso,
              // e o imprevisto, com caixa, parecia o botão principal.
              FilledButton.icon(
                style: AppButtonStyles.compact,
                onPressed: onTap == null ? null : () => onTap(true),
                icon: const Icon(AppIcons.check, size: 18),
                label: const Text('Confirmo'),
              ),
              TextButton(
                style: AppButtonStyles.compactText,
                onPressed: onTap == null ? null : () => onTap(false),
                child: const Text('Imprevisto'),
              ),
            ],
          ),
        ),
      true => AppNotice(
          tone: AppTone.success,
          title: 'Você confirmou presença',
          message: 'Se algo mudar, avise por aqui.',
          action: TextButton(
            style: AppButtonStyles.compactText,
            onPressed: onTap == null ? null : () => onTap(false),
            child: const Text('Imprevisto'),
          ),
        ),
      false => AppNotice(
          tone: AppTone.warning,
          icon: AppIcons.calendarX,
          title: 'Você avisou que surgiu um imprevisto',
          message: switch (widget.event.coverOffers[widget.myId]) {
            null =>
              'Quem lidera já foi avisado e vai achar alguém no seu lugar.',
            final offer =>
              '${offer.name} se ofereceu para cobrir. Falta quem lidera aprovar.',
          },
          action: TextButton(
            style: AppButtonStyles.compactText,
            onPressed: onTap == null ? null : () => onTap(true),
            child: const Text('Agora posso'),
          ),
        ),
    };
  }
}

/// Alguém respondeu "não posso": quem lidera troca (ou aprova quem se
/// ofereceu), e quem está fora da escala pode se oferecer para cobrir.
class _DeclinedBand extends ConsumerStatefulWidget {
  const _DeclinedBand({
    required this.event,
    required this.person,
    required this.canManage,
  });

  final Event event;
  final ({String id, String name}) person;
  final bool canManage;

  @override
  ConsumerState<_DeclinedBand> createState() => _DeclinedBandState();
}

class _DeclinedBandState extends ConsumerState<_DeclinedBand> {
  bool _sending = false;

  Future<void> _run(
    Future<Event> Function(EventRepository repo, String eventId, String forId)
        action,
  ) async {
    setState(() => _sending = true);
    try {
      await action(
        ref.read(eventRepositoryProvider),
        widget.event.id,
        widget.person.id,
      );
    } on ApiException catch (error) {
      if (mounted) showAppSnackBar(context, error.message, tone: AppTone.danger);
    } finally {
      // Também no erro: "alguém já se ofereceu" muda o que a faixa mostra.
      ref.invalidate(eventProvider(widget.event.id));
      invalidateAgendaSchedules(ref, widget.event.teamId);
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final p = widget.person;
    final offer = event.coverOffers[p.id];
    final roles = joinNames(event.positionsForMembership(p.id));
    VoidCallback? when(VoidCallback action) => _sending ? null : action;

    if (!widget.canManage) {
      return offer == null
          ? AppNotice(
              tone: AppTone.primary,
              icon: AppIcons.handHeart,
              title: '${p.name} não pode servir neste dia',
              message: 'Você pode cobrir $roles? Quem lidera aprova a troca.',
              action: TextButton(
                style: AppButtonStyles.compactText,
                onPressed: when(() => _run((r, e, f) => r.offerCover(e, f))),
                child: const Text('Posso cobrir'),
              ),
            )
          : AppNotice(
              tone: AppTone.info,
              title: 'Você se ofereceu para cobrir ${p.name}',
              message: 'Falta quem lidera aprovar.',
              action: TextButton(
                style: AppButtonStyles.compactText,
                onPressed: when(() => _run((r, e, f) => r.withdrawCover(e, f))),
                child: const Text('Desistir'),
              ),
            );
    }

    void substituir() =>
        context.push('/agenda/${event.id}/escalar?substituir=${p.id}');
    return AppNotice(
      tone: AppTone.danger,
      icon: AppIcons.calendarX,
      title: '${p.name} avisou que surgiu um imprevisto',
      message: offer == null
          ? '${p.name} ${event.rolesPhraseFor(p.id) ?? ''}'.trim()
          : '${offer.name} se ofereceu para cobrir $roles.',
      action: offer == null
          ? TextButton.icon(
              style: AppButtonStyles.compactText,
              onPressed: substituir,
              icon: const Icon(AppIcons.arrowsLeftRight, size: 18),
              label: Text('Substituir ${_firstName(p.name)}'),
            )
          : Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                TextButton(
                  style: AppButtonStyles.compactText,
                  onPressed:
                      when(() => _run((r, e, f) => r.approveCover(e, f))),
                  child: Text('Aprovar ${_firstName(offer.name)}'),
                ),
                TextButton(
                  style: AppButtonStyles.compactText,
                  onPressed: substituir,
                  child: const Text('Escolher outra pessoa'),
                ),
              ],
            ),
    );
  }
}

/// Faixa de alerta quando alguém escalado já tinha avisado que não pode.
///
/// Fica logo acima de "Equipe escalada", e não no topo da tela: assim não
/// disputa atenção com o destaque pessoal ("VOCÊ") e aparece colada na lista
/// de nomes a que se refere.
class _UnavailableWarningBand extends StatelessWidget {
  const _UnavailableWarningBand({
    required this.event,
    required this.people,
    required this.canManage,
    required this.myMembershipId,
  });

  final Event event;
  final List<UnavailableMember> people;
  final bool canManage;
  final String? myMembershipId;

  @override
  Widget build(BuildContext context) {
    final meu = people
        .where((p) => p.membershipId == myMembershipId)
        .firstOrNull;

    // **Quem avisou lê em segunda pessoa, e em âmbar.** A Maria lia, em
    // vermelho, "Maria avisou que não pode neste dia" — sobre ela mesma, com
    // o tom de erro. O que ela precisa saber é que o recado chegou.
    if (meu != null && !canManage) {
      return AppNotice(
        tone: AppTone.warning,
        icon: AppIcons.calendarX,
        title: 'Você avisou que não pode neste dia',
        message: [
          if (meu.reason?.isNotEmpty ?? false) 'Motivo: ${meu.reason}.',
          'Quem lidera já foi avisado e vai achar alguém no seu lugar.',
        ].join(' '),
      );
    }

    final names = joinNames(people.map((p) => p.displayName));
    final single = people.length == 1;

    // O que cada um faz, e o motivo quando existe: é o que o líder precisa
    // para trocar sem esquecer o ministrante. Ninguém é obrigado a justificar.
    final linhas = [
      for (final p in people)
        [
          if (event.rolesPhraseFor(p.membershipId) case final funcoes?)
            '${p.displayName} $funcoes',
          if (p.reason?.isNotEmpty ?? false) '(${p.reason})',
        ].join(' '),
    ].where((linha) => linha.isNotEmpty);

    return AppNotice(
      tone: canManage ? AppTone.danger : AppTone.warning,
      icon: AppIcons.calendarX,
      title: single
          ? '$names avisou que não pode neste dia'
          : '$names avisaram que não podem neste dia',
      message: [
        ...linhas,
        if (!canManage) 'Quem lidera já sabe.',
      ].join('\n'),
      action: canManage
          ? Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (final p in people)
                  TextButton.icon(
                    style: AppButtonStyles.compactText,
                    onPressed: () => context.push(
                      '/agenda/${event.id}/escalar?substituir=${p.membershipId}',
                    ),
                    icon: const Icon(AppIcons.arrowsLeftRight, size: 18),
                    label: Text('Substituir ${_firstName(p.displayName)}'),
                  ),
              ],
            )
          : null,
    );
  }
}

String _firstName(String name) => name.trim().split(RegExp(r'\s+')).first;

/// Quem toca o quê nesta escala.
///
/// O vazio deixou de ser uma frase mandando procurar: dizia "O líder pode
/// montar a escala pelo menu", num app em que "o menu" são três pontinhos no
/// canto superior. **A ação principal de uma escala recém-criada é escalar a
/// equipe** — ela agora é um botão, no lugar onde a falta é percebida, com a
/// mesma forma do botão de montar o repertório logo abaixo.
class _TeamSection extends StatelessWidget {
  const _TeamSection({
    required this.event,
    required this.canManage,
    this.myMembershipId,
  });

  final Event event;
  final bool canManage;
  final String? myMembershipId;

  @override
  Widget build(BuildContext context) {
    final empty = event.assignments.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Equipe escalada',
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          trailing: canManage && !empty
              ? TextButton.icon(
                  onPressed: () => context.push('/agenda/${event.id}/escalar'),
                  icon: const Icon(AppIcons.pencilSimple, size: 18),
                  label: const Text('Editar'),
                )
              : null,
        ),
        if (empty)
          _EmptySection(
            message: canManage
                ? 'Ninguém escalado ainda.'
                : 'A equipe desta escala ainda não foi definida.',
            action: canManage
                ? TextButton.icon(
                    style: AppButtonStyles.compactText,
                    onPressed: () =>
                        context.push('/agenda/${event.id}/escalar'),
                    icon: const Icon(AppIcons.userPlus, size: 18),
                    label: const Text('Escalar equipe'),
                  )
                : null,
          )
        else
          _AssignedTeamCard(
            groups: event.assignments,
            minister: event.minister,
            showRegistryBadge: canManage,
            myMembershipId: myMembershipId,
            confirmations:
                event.isDraft ? const {} : event.confirmations,
            unavailable: {
              for (final person in event.unavailable)
                person.membershipId: person.reason,
            },
          ),
      ],
    );
  }
}

/// Um bloco vazio que diz o que falta **e** oferece o caminho.
///
/// Os vazios da escala diziam "Toque em ‘Escalar’ para escolher quem toca o
/// quê" — mandando procurar um botão de texto pequeno no cabeçalho, num canto
/// que o olho não visita. A ação agora mora dentro do próprio vazio.
class _EmptySection extends StatelessWidget {
  const _EmptySection({required this.message, this.action});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.md),
            action!,
          ],
        ],
      ),
    );
  }
}

/// A escala inteira em um cartão, com uma seção por função.
///
/// Um cartão por função gastava a tela toda para mostrar cinco nomes: cada
/// pessoa vinha embrulhada em sombra, borda e margem própria. Aqui a função
/// aparece **uma vez** como cabeçalho e as pessoas dela vêm listadas logo
/// abaixo — inclusive quando são várias, que era o caso em que "Vocalista"
/// acabava escrito duas vezes.
///
/// **Com muita gente, a lista se recolhe.** Uma escala de banda completa com
/// multimídia passa de doze pessoas, e doze linhas empurravam o repertório
/// para fora da tela — sendo que **o repertório é o que traz o músico a esta
/// tela**. Aparecem [_collapsedLimit] nomes e uma linha dizendo quantos
/// faltam; quem quer a lista inteira toca nela. O corte segue a ordem das
/// funções, então o que fica visível é o topo da escala (ministrante,
/// vocais), e não cinco nomes quaisquer.
///
/// **O recolhimento não vale para as músicas**: elas continuam inteiras, e por
/// isso o comportamento mora aqui e não numa seção genérica.
class _AssignedTeamCard extends StatefulWidget {
  const _AssignedTeamCard({
    required this.groups,
    this.minister,
    this.unavailable = const {},
    this.confirmations = const {},
    this.showRegistryBadge = false,
    this.myMembershipId,
  });

  final List<AssignmentGroup> groups;

  /// membershipId -> confirmou ou não pode. Ver [Event.confirmations].
  final Map<String, bool> confirmations;

  /// Para destacar as linhas de quem está olhando: na lista de doze nomes, o
  /// músico procura o próprio.
  final String? myMembershipId;

  /// "Fora do cadastro" é recado de gestão: diz a quem monta a escala que a
  /// pessoa não tem aquela função na ficha. Para o integrante era um alerta
  /// âmbar ao lado do próprio nome — "fui escalada errado?" — sobre algo que
  /// ele não resolve.
  final bool showRegistryBadge;

  /// Quem conduz a ministração do louvor.
  final EventMinister? minister;

  /// membershipId -> motivo (ou nulo) de quem avisou que não pode neste dia.
  final Map<String, String?> unavailable;

  @override
  State<_AssignedTeamCard> createState() => _AssignedTeamCardState();
}

class _AssignedTeamCardState extends State<_AssignedTeamCard> {
  /// Quantos nomes ficam à vista antes de "Ver mais".
  ///
  /// Cinco é o tamanho da banda mínima (ministrante, violão, baixo, bateria,
  /// vocal) — abaixo disso a escala já cabe inteira, e recolher seria esconder
  /// o que não atrapalha.
  static const int _collapsedLimit = 5;

  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final groups = widget.groups;
    final total = groups.fold<int>(0, (sum, g) => sum + g.members.length);

    // Com **um** a mais que o limite, esconder essa pessoa gastaria a mesma
    // linha que mostrá-la. O corte só compensa a partir de dois — a mesma
    // conta que a pilha de avatares faz antes de escrever "+N".
    final recolhivel = total > _collapsedLimit + 1;
    final mostrando = recolhivel && !_expanded ? _collapsedLimit : total;

    // O corte atravessa os grupos: uma função pode entrar pela metade, e a
    // contagem no cabeçalho dela continua sendo a de verdade — é ela que diz
    // que ainda há gente ali embaixo.
    final sections = <Widget>[];
    final ministerId = widget.minister?.membershipId;
    var ministerVisible = false;
    var restante = mostrando;
    for (final group in groups) {
      if (restante <= 0) break;
      final visiveis = group.members.length <= restante
          ? group.members
          : group.members.take(restante).toList();
      restante -= visiveis.length;
      // O selo só na primeira vez que o nome aparece: quem ministra e toca
      // teclado não precisa de "Ministrante" duas vezes.
      final tagMinister = !ministerVisible;
      ministerVisible = ministerVisible ||
          visiveis.any((m) => m.membershipId == ministerId);
      if (sections.isNotEmpty) {
        sections.addAll([
          const SizedBox(height: AppSpacing.md),
          Divider(color: scheme.outlineVariant, height: 1),
          const SizedBox(height: AppSpacing.md),
        ]);
      }
      sections.add(
        _AssignmentGroupSection(
          group: group,
          visibleMembers: visiveis,
          unavailable: widget.unavailable,
          confirmations: widget.confirmations,
          showRegistryBadge: widget.showRegistryBadge,
          myMembershipId: widget.myMembershipId,
          ministerMembershipId: tagMinister ? ministerId : null,
        ),
      );
    }

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // O ministrante vem como selo ao lado do nome (12/2026). A linha
          // própria só fica quando o nome dele não está à vista — não foi
          // escalado numa função ou ficou na parte recolhida —, porque quem
          // ministra é a primeira pergunta de quem abre a escala.
          if (widget.minister != null && !ministerVisible) ...[
            _MinisterBanner(
              name: widget.minister!.displayName,
              // Quem ministra e avisou que não pode é a ausência mais cara do
              // domingo, e a linha dele era a única sem o selo.
              isUnavailable:
                  widget.unavailable.containsKey(widget.minister!.membershipId),
              unavailableReason:
                  widget.unavailable[widget.minister!.membershipId],
            ),
            const SizedBox(height: AppSpacing.md),
            Divider(color: scheme.outlineVariant, height: 1),
            const SizedBox(height: AppSpacing.md),
          ],
          ...sections,
          if (recolhivel) ...[
            // A mesma folga do fio entre funções: sem a de baixo, o anel de
            // foco do botão encostava no fio.
            const SizedBox(height: AppSpacing.md),
            Divider(color: scheme.outlineVariant, height: 1),
            const SizedBox(height: AppSpacing.md),
            _MoreMembersButton(
              hidden: total - mostrando,
              expanded: _expanded,
              onTap: () => setState(() => _expanded = !_expanded),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Ver mais 4 integrantes" / "Ver menos".
///
/// O número vai escrito, e não "Ver todos": quem lê precisa saber se o que
/// falta são dois nomes ou dez antes de decidir abrir — é a diferença entre um
/// toque e perder o repertório de vista.
class _MoreMembersButton extends StatelessWidget {
  const _MoreMembersButton({
    required this.hidden,
    required this.expanded,
    required this.onTap,
  });

  final int hidden;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = expanded
        ? 'Ver menos'
        : hidden == 1
            ? 'Ver mais 1 integrante'
            : 'Ver mais $hidden integrantes';

    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(
        expanded ? AppIcons.caretUp : AppIcons.caretDown,
        size: 20,
      ),
      label: Text(label),
      style: TextButton.styleFrom(
        // Largura inteira: a linha inteira é o alvo, como nas listas do app.
        minimumSize: const Size.fromHeight(AppSpacing.touchTarget),
      ).merge(AppButtonStyles.link),
    );
  }
}

/// Quem conduz a ministracao, no topo da equipe escalada.
///
/// Linha discreta acima das funcoes: e a primeira pergunta de quem abre a
/// escala pensando "quem vai conduzir?". Sem faixa colorida — o peso vem do
/// rotulo e do icone.
class _MinisterBanner extends StatelessWidget {
  const _MinisterBanner({
    required this.name,
    this.isUnavailable = false,
    this.unavailableReason,
  });

  final String name;
  final bool isUnavailable;
  final String? unavailableReason;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      children: [
        Icon(
          AppIcons.userSound,
          size: 18,
          color: scheme.onSurfaceVariant,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Ministrante · ',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextSpan(
                  text: name,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (isUnavailable) UnavailableBadge(reason: unavailableReason),
      ],
    );
  }
}

class _AssignmentGroupSection extends StatelessWidget {
  const _AssignmentGroupSection({
    required this.group,
    required this.visibleMembers,
    required this.unavailable,
    this.confirmations = const {},
    this.showRegistryBadge = false,
    this.myMembershipId,
    this.ministerMembershipId,
  });

  final Map<String, bool> confirmations;
  final AssignmentGroup group;
  final String? myMembershipId;
  final String? ministerMembershipId;

  /// Quem desta função aparece agora. Pode ser um pedaço de [group.members]
  /// quando o cartão está recolhido — a contagem do cabeçalho continua sendo a
  /// do grupo inteiro, e é ela que avisa que há mais gente.
  final List<AssignmentMember> visibleMembers;

  final Map<String, String?> unavailable;
  final bool showRegistryBadge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // Sem `category`: o backend so devolve o nome da funcao no grupo
            // da escala. O mapa de icones resolve pelo nome.
            // Cinza, e não violeta: é cabeçalho de grupo, e o violeta do app
            // diz "é aqui que você entra". Cinco funções em violeta faziam a
            // escala inteira gritar.
            PositionIcon(
              group.positionName,
              size: 15,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                group.positionName,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            // Com mais de uma pessoa na função, dizer quantas evita ter de
            // contar os avatares.
            if (group.members.length > 1)
              Text(
                '${group.members.length}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        for (var i = 0; i < visibleMembers.length; i++)
          _AssignedMemberRow(
            member: visibleMembers[i],
            unavailableReason: unavailable[visibleMembers[i].membershipId],
            isUnavailable:
                unavailable.containsKey(visibleMembers[i].membershipId),
            showRegistryBadge: showRegistryBadge,
            confirmed: confirmations[visibleMembers[i].membershipId],
            isMe: visibleMembers[i].membershipId == myMembershipId,
            isMinister: visibleMembers[i].membershipId == ministerMembershipId,
            isLast: i == visibleMembers.length - 1,
          ),
      ],
    );
  }
}

class _AssignedMemberRow extends StatelessWidget {
  const _AssignedMemberRow({
    required this.member,
    required this.unavailableReason,
    required this.isUnavailable,
    required this.isLast,
    this.showRegistryBadge = false,
    this.isMe = false,
    this.isMinister = false,
    this.confirmed,
  });

  /// `true` confirmou, `false` respondeu que não pode, nulo sem resposta.
  final bool? confirmed;
  final AssignmentMember member;
  final String? unavailableReason;
  final bool isUnavailable;
  final bool isLast;
  final bool showRegistryBadge;
  final bool isMe;
  final bool isMinister;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasNote = member.note?.isNotEmpty ?? false;

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.sm),
      child: Row(
        children: [
          // A foto da conta quando ela existe, a inicial quando não.
          // Quem monta o endereço, mostra a inicial enquanto a imagem
          // carrega e volta para ela se o carregamento falhar é o próprio
          // [AppAvatar] — a lista não pode ficar com buraco nem com ícone
          // quebrado quando a rede da igreja oscila.
          AppAvatar(
            name: member.displayName,
            imageUrl: member.avatarUrl,
            radius: 14,
          ),
          const SizedBox(width: AppSpacing.sm),
          // O recado na mesma linha, depois do nome; o longo quebra para
          // baixo, inteiro.
          Expanded(
            child: Text.rich(
              TextSpan(
                text:
                    isMe ? '${member.displayName} (você)' : member.displayName,
                style: isMe
                    ? theme.textTheme.bodyLarge?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      )
                    : theme.textTheme.bodyLarge,
                children: [
                  if (isMinister)
                    const WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                        padding: EdgeInsets.only(left: AppSpacing.sm),
                        child: AppBadge(label: 'Ministrante'),
                      ),
                    ),
                  if (hasNote)
                    TextSpan(
                      text: '  ${member.note!}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                ],
              ),
            ),
          ),
          // A etiqueta ao lado do nome diz *quem*; a faixa acima diz que
          // há um problema. Uma sem a outra obriga a procurar.
          if (isUnavailable)
            UnavailableBadge(reason: unavailableReason)
          else if (confirmed == false)
            const AppBadge(label: 'Não pode', tone: AppTone.danger)
          else if (confirmed == true)
            // Ícone, e não selo: oito "Confirmou" em fila pesam mais que
            // o único "Não pode" que importa.
            Tooltip(
              message: 'Confirmou presença',
              child: Icon(
                AppIcons.checkCircleFill,
                size: 18,
                color: AppStatusColors.of(context)
                    .resolve(AppTone.success, scheme)
                    .foreground,
              ),
            )
          else if (showRegistryBadge && !member.isRegisteredForPosition)
            AppBadge(
              label: 'Fora do cadastro',
              tone: AppTone.warning,
              semanticsLabel: '${member.displayName} não tem esta função '
                  'no cadastro da equipe',
            ),
        ],
      ),
    );
  }
}

/// Repertório da escala, com uma seção por culto.
///
/// O cabeçalho do culto aparece sempre, mesmo quando a escala tem um só: é o
/// que faz "3ª música" querer dizer a mesma coisa em toda escala, e é o que
/// impede o vocalista da noite de ensaiar o repertório da manhã.
///
/// O tom aparece ao lado de cada música porque é a informação que o músico
/// procura primeiro. Quando esta escala mudou o tom, ele vem destacado — a
/// mesma canção sobe ou desce conforme quem canta.
class _SongsSection extends StatelessWidget {
  const _SongsSection({
    required this.event,
    required this.canEdit,
    this.ministering = false,
  });

  final Event event;

  /// Monta as músicas: a liderança e, na escala publicada, quem a ministra.
  final bool canEdit;

  /// Quem lê ministra esta escala sem liderar a equipe: as músicas são dela.
  final bool ministering;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final timezone =
        event.timezone.isEmpty ? 'America/Sao_Paulo' : event.timezone;
    final grupos = event.songsByService;
    final diaDoCulto = eventLocalTime(event.startsAt, timezone);
    final comOrdem = event.serviceItems.isNotEmpty;
    final vazia = event.songs.isEmpty && !comOrdem;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: comOrdem ? 'Ordem do culto' : 'Músicas',
          // No modo "na hora" a linha de apoio impede a lista de ser lida
          // como escala pela metade. Vazia, quem diz isso é o quadro abaixo.
          subtitle: event.isRepertoireOnTheFly && event.songs.isNotEmpty
              ? 'Repertório definido na hora, no culto.'
              : null,
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          // Com músicas, "Editar" no cabeçalho. Sem nenhuma, a ação mora no
          // vazio logo abaixo — menos no modo "na hora" para quem lidera, em
          // que anotar uma música continua possível mas não é convidado.
          trailing: canEdit && (!vazia || event.isRepertoireOnTheFly)
              ? TextButton.icon(
                  onPressed: () => context.push(
                    '/agenda/${event.id}/repertorio',
                    extra: event,
                  ),
                  icon: Icon(
                    vazia ? AppIcons.plus : AppIcons.pencilSimple,
                    size: 18,
                  ),
                  label: Text(vazia ? 'Anotar' : 'Editar'),
                )
              : null,
        ),
        // Escala inteira sem música: um aviso só. Repetir "sem músicas" em cada
        // culto diria a mesma coisa duas vezes e ocuparia o dobro da tela.
        if (vazia)
          _EmptySection(
            message: switch ((event.isRepertoireOnTheFly, canEdit)) {
              // Nada de "ainda": o "ainda" promete uma lista que não vem.
              (true, _) =>
                'As músicas desta escala são definidas na hora, no culto.',
              (false, true) when ministering =>
                'Você ministra esta escala: as músicas são escolhidas por você.',
              (false, true) => 'Nenhuma música escolhida ainda.',
              (false, false) => 'O repertório ainda não foi definido.',
            },
            action: switch ((event.isRepertoireOnTheFly, canEdit)) {
              (false, true) => TextButton.icon(
                  style: AppButtonStyles.compactText,
                  onPressed: () => context.push(
                    '/agenda/${event.id}/repertorio',
                    extra: event,
                  ),
                  icon: const Icon(AppIcons.playlist, size: 18),
                  label: const Text('Escolher músicas'),
                ),
              // A porta que este vazio abre para quem não lidera. A escala
              // chega à equipe com as músicas em aberto, e é aí que a sugestão
              // tem chance de ser acolhida. A data vem preenchida com a do
              // culto. Culto que já passou não oferece nada: o servidor recusa
              // sugestão com data no passado.
              (_, false) when !_jaPassou(diaDoCulto) => TextButton.icon(
                  style: AppButtonStyles.compactText,
                  onPressed: () => showSuggestSongSheet(
                    context,
                    teamId: event.teamId,
                    targetDate: diaDoCulto,
                  ),
                  icon: const Icon(AppIcons.lightbulb, size: 18),
                  label: const Text('Sugerir uma música'),
                ),
              _ => null,
            },
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < grupos.length; i++) ...[
                  if (i > 0) ...[
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: scheme.outlineVariant, height: 1),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  _ServiceSongsSection(
                    teamId: event.teamId,
                    eventId: event.id,
                    service: grupos[i].service,
                    songs: grupos[i].songs,
                    order: event.orderOf(grupos[i].service, grupos[i].songs),
                    timezone: timezone,
                    onTheFly: event.isRepertoireOnTheFly,
                  ),
                ],
              ],
            ),
          ),
        if (event.songs.isNotEmpty) EventOfflineStatusRow(event: event),
        // Ouvir tudo em sequência é o que o músico faz na véspera do ensaio:
        // um toque em vez de abrir música por música.
        if (youtubeListenUrl(event) case final url?)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: AppButtonStyles.compactText,
                onPressed: () => openExternalLink(context, url),
                icon: const Icon(AppIcons.playCircle, size: 18),
                label: Text(
                  youtubeListenCount(event) == 1
                      ? 'Ouvir no YouTube'
                      : 'Ouvir as ${youtubeListenCount(event)} músicas no YouTube',
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// O dia do culto já ficou para trás.
///
/// Comparado no relógio do aparelho de propósito, e não no fuso da igreja: é o
/// mesmo corte que o `showDatePicker` da folha de sugerir usa como `firstDate`,
/// e divergir dele deixaria o seletor abrir com uma data anterior ao próprio
/// limite.
bool _jaPassou(DateTime diaDoCulto) {
  final hoje = DateTime.now();
  return DateTime(diaDoCulto.year, diaDoCulto.month, diaDoCulto.day)
      .isBefore(DateTime(hoje.year, hoje.month, hoje.day));
}

/// Um culto e o repertório dele. Mesma forma da seção de função em "Equipe
/// escalada": o rótulo uma vez no topo, os itens listados abaixo.
class _ServiceSongsSection extends StatelessWidget {
  const _ServiceSongsSection({
    required this.teamId,
    required this.eventId,
    required this.service,
    required this.songs,
    required this.order,
    required this.timezone,
    required this.onTheFly,
  });

  final String teamId;
  final String eventId;
  final EventService service;
  final List<EventSong> songs;

  /// [songs] com a oração, os avisos e a pregação nos lugares deles.
  final List<ServiceEntry> order;
  final String timezone;

  /// O repertório desta escala sai no culto. Muda o que o culto sem música
  /// diz: "falta montar" vira "é assim que vai ser".
  final bool onTheFly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rows = setlistRows(order);
    final titled = rows.any((row) => row is MomentRow);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sol ou lua e a hora, sem contagem (12/2026): a lista logo abaixo já
        // mostra quantas são.
        ServiceTimeLabel(
          label: service.label,
          startsAt: service.startsAt,
          timezone: timezone,
          style: theme.textTheme.titleSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        // Culto sem música numa escala que já tem repertório é informação, não
        // vazio: quer dizer que falta montar este aqui.
        if (songs.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              onTheFly
                  ? 'Definido na hora.'
                  : 'Repertório ainda não montado.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final row in rows)
          switch (row) {
            MomentRow(:final title) => _MomentTitle(title),
            EntryRow(entry: final EventSong song) => _SongRow(
                teamId: teamId,
                eventId: eventId,
                song: song,
                position: songs.indexOf(song) + 1,
                serviceSongs: songs,
              ),
            EntryRow(entry: final EventServiceItem item) =>
              _ServiceItemRow(item: item, flush: titled),
          },
        // Modo culto: o leitor com a cifra, da primeira música em diante.
        if (songs.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: Consumer(
              builder: (context, ref, _) {
                // Click do culto: só onde há motor e alguma música tem BPM.
                final click =
                    (ref.watch(metronomeSupportedProvider).valueOrNull ??
                            false) &&
                        songs.any((s) => (s.tempoBpm ?? s.bpm) != null);
                return Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    TextButton.icon(
                      style: AppButtonStyles.compactText,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => EventLyricsScreen(
                            teamId: teamId,
                            eventId: eventId,
                            songs: songs,
                            initialIndex: 0,
                            chordMode: true,
                          ),
                        ),
                      ),
                      icon: const Icon(AppIcons.playCircle, size: 18),
                      label: const Text('Modo culto'),
                    ),
                    if (click)
                      TextButton.icon(
                        style: AppButtonStyles.compactText,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => EventClickScreen(
                              teamId: teamId,
                              songs: songs,
                              initialIndex: 0,
                            ),
                          ),
                        ),
                        icon: const Icon(AppIcons.metronome, size: 18),
                        label: const Text('Click'),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
        if (setlistDurationLabel(songs) case final total?)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              'Duração das músicas: ${total[0].toLowerCase()}${total.substring(1)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// O título de um momento, uma vez, acima das músicas dele.
class _MomentTitle extends StatelessWidget {
  const _MomentTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: AppColors.sectionLabel(theme.colorScheme),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Oração, avisos ou pregação entre as músicas. Sem número (ele conta músicas)
/// e no cinza de apoio: a lista continua sendo lida pelas músicas.
class _ServiceItemRow extends StatelessWidget {
  const _ServiceItemRow({required this.item, required this.flush});

  final EventServiceItem item;

  /// Alinhado aos títulos de momento, quando o culto tem algum.
  final bool flush;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: EdgeInsets.only(
        // Alinhado ao título das músicas: a coluna do número mais o vão do
        // `ListTile`, que encolhe com a densidade no navegador do computador.
        left: flush
            ? 0
            : MediaQuery.textScalerOf(context).scale(24) +
                AppSpacing.md +
                theme.visualDensity.horizontal * 2,
        top: flush ? AppSpacing.lg : AppSpacing.sm,
        bottom: flush ? 0 : AppSpacing.sm,
      ),
      child: Text.rich(
        TextSpan(
          text: item.label,
          style: theme.textTheme.titleSmall?.copyWith(color: color),
          children: [
            if (item.note case final note?)
              TextSpan(
                text: '  $note',
                style: theme.textTheme.bodySmall?.copyWith(color: color),
              ),
          ],
        ),
      ),
    );
  }
}

/// A linha de apoio da música na escala: "314 CC · Cantor Cristão". O momento
/// fica no título do trecho ([_MomentTitle]).
///
/// O artista vem depois do hinário, e o recado por último: identificar a
/// música, e só então o resto. Nulo quando nada disso existe, para o `ListTile` não abrir uma
/// segunda linha vazia.
String? _subtitleOf(EventSong song) {
  final partes = [
    if (song.hymnal != null) song.hymnal!.label,
    if (song.artist != null && song.artist!.isNotEmpty) song.artist!,
    if (song.note != null && song.note!.isNotEmpty) song.note!,
  ];
  return partes.isEmpty ? null : partes.join(' · ');
}

class _SongRow extends ConsumerWidget {
  const _SongRow({
    required this.teamId,
    required this.eventId,
    required this.song,
    required this.position,
    this.serviceSongs = const [],
  });

  final String teamId;
  final String eventId;
  final EventSong song;
  final int position;

  /// As músicas do mesmo culto: a letra passa de uma para a outra.
  final List<EventSong> serviceSongs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasKey = song.key != null && song.key!.isNotEmpty;
    // `Material` transparente em volta: o [AppCard] é uma superfície pintada,
    // e sem isto a onda do toque ia parar no `Material` do `Scaffold`, atrás
    // do cartão — a linha da música não dava sinal nenhum de ter sido tocada,
    // justamente na linha que abre a cifra.
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        dense: true,
        // Folga à direita e canto redondo: o realce do toque vira uma faixa
        // dentro do cartão, e o selo do tom sai da borda.
        contentPadding: const EdgeInsets.only(right: AppSpacing.sm),
        minLeadingWidth: 24,
        horizontalTitleGap: AppSpacing.md,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        // O que faltava: o vocalista e o instrumentista viam título, tom e
        // recado, mas não alcançavam a cifra nem a letra -- que é justamente o
        // que se procura antes de tocar. Vale para MEMBER, não só para o líder.
        onTap: () => showEventSongSheet(
          context: context,
          teamId: teamId,
          eventId: eventId,
          song: song,
          serviceSongs: serviceSongs,
        ),
        // A posição na ordem do culto. Cresce com a fonte: em 24 fixos o "10"
        // quebrava em duas linhas.
        leading: SizedBox(
          width: MediaQuery.textScalerOf(context).scale(24),
          child: Center(
            child: Text(
              '$position',
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        // A etiqueta fica ao lado do título, e não no `trailing`: ali já está o
        // tom, e dois selos disputando a mesma ponta espremiam os dois numa
        // linha que o nome da música já ocupa.
        title: Row(
          children: [
            Flexible(
              child: Text(
                song.title,
                // Em uma linha, "Graças Dou por Minha V…" não dizia qual era.
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                // O peso da tela de editar as músicas (12/2026): o nome é o
                // que se procura na lista.
                style: theme.textTheme.titleSmall,
              ),
            ),
            if (song.isNew) ...[
              const SizedBox(width: AppSpacing.sm),
              const AppBadge(
                label: 'Nova',
                tone: AppTone.info,
                semanticsLabel: 'Música nova: a equipe ainda não tocou esta',
              ),
            ],
          ],
        ),
        // "314 CC · Cantor Cristão" -- discreto e compacto, na linha de
        // apoio. O hinário identifica a música (a igreja pede "314", não
        // "Estou Seguro").
        //
        // **Sem placeholder.** A música que não tem hinário nem artista não
        // ganha um traço no lugar: a maioria das linhas é assim, e um marcador
        // de vazio em cada uma seria mais tinta que as próprias músicas.
        subtitle: _subtitleOf(song) == null
            ? null
            : Text(
                _subtitleOf(song)!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                // O `dense` encolhia a linha para 12px.
                style: theme.textTheme.bodySmall,
              ),
        trailing: !hasKey
            ? null
            : AppBadge(
                label: song.key!,
                tone: song.hasCustomKey ? AppTone.primary : AppTone.neutral,
                semanticsLabel: song.hasCustomKey
                    ? 'Tom desta escala: ${song.key}'
                    : 'Tom: ${song.key}',
              ),
      ),
    );
  }
}
