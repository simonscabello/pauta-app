import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/app_breakpoints.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/domain/person_fields.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_badge.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/greeting_header.dart';
import '../../auth/application/auth_controller.dart';
import '../../kudos/data/kudo_repository.dart';
import '../../kudos/domain/kudo.dart';
import '../../kudos/presentation/kudo_widgets.dart';
import '../../onboarding/domain/member_tour.dart';
import '../../onboarding/presentation/tour_target.dart';
import '../data/team_repository.dart';
import '../domain/team_models.dart';

/// A aba Equipe: o painel da equipe, com tudo o que ela tem, por assunto.
///
/// **Era a lista de integrantes com uma engrenagem em cima.** A lista inteira
/// (vinte e poucas pessoas) empurrava o resto para baixo, e a configuração
/// ficava em "Gerenciar equipe", atrás de um ícone que só existia no celular e
/// que ninguém adivinha o que guarda. Agora a aba é um menu: a lista virou a
/// linha "Integrantes", com tela própria ([TeamMembersScreen]), e o que estava
/// em Gerenciar equipe veio para cá, separado por assunto.
///
/// **Quatro grupos**: Músicas, Pessoas, Escalas e Configurações. Quem não
/// lidera vê só as linhas que pode abrir — repertório, sugestões, integrantes e
/// aniversários —, e o grupo sem nenhuma linha some inteiro. As linhas
/// condicionais entram com `if` na lista: o [AppGroup] desenha divisor antes de
/// cada filho, mesmo vazio.
///
/// **O repertório continua para todo mundo.** Ele já esteve atrás da
/// engrenagem, e o integrante que precisava da cifra antes do ensaio não tinha
/// como abri-lo. Quem lidera continua sendo o único que escreve; isso é
/// decidido lá dentro, e não escondendo a porta.
class TeamHubScreen extends ConsumerWidget {
  const TeamHubScreen({super.key, required this.teamId});

  final String teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final myTeam = auth.teams.where((t) => t.teamId == teamId).firstOrNull ??
        auth.teams.firstOrNull;
    final canManage = myTeam?.canManage ?? false;
    final wide = AppBreakpoints.of(context).isWide;

    // A lista só decide a linha de aniversários: enquanto carrega, ou se
    // falhar, ela não aparece — o menu não espera pela equipe.
    final members = ref.watch(membersProvider(teamId)).valueOrNull;
    final birthdays =
        members == null
            ? null
            : _birthdayRow(
                context,
                members,
                canManage,
                teamId: teamId,
                myMembershipId: myTeam?.membershipId,
              );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AppContentWidth.reading(
          child: Column(
            children: [
              // O mesmo cabeçalho de Início e Agenda ([TabHeader]): as quatro
              // abas abrem com o título grande.
              TabHeader(
                title: 'Equipe',
                teamName: myTeam?.name,
                activeTeamId: teamId,
                showTeamSwitcher: !wide,
                teams: [
                  for (final item in auth.teams)
                    (id: item.teamId, name: item.name),
                ],
                onTeamChanged: (id) =>
                    ref.read(activeTeamIdProvider.notifier).select(id),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async =>
                      ref.refresh(membersProvider(teamId).future),
                  // Sem texto de apoio, o título sozinho diz aonde a linha
                  // leva; um ponto maior que o das linhas comuns.
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      textTheme: Theme.of(context).textTheme.copyWith(
                            titleSmall:
                                Theme.of(context).textTheme.titleMedium,
                          ),
                    ),
                    child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      AppSpacing.xs,
                      AppSpacing.screenPadding,
                      AppSpacing.xxl,
                    ),
                    children: [
                      // Cada grupo é filho direto da lista: o alvo do tour não
                      // pode morar numa lista preguiçosa.
                      AppGroup(
                        title: 'Músicas',
                        children: [
                          TourTarget(
                            id: TourTargetIds.teamRepertoire,
                            child: AppGroupRow(
                              icon: AppIcons.musicNotes,
                              title: 'Repertório',
                              onTap: () => context.push('/equipe/musicas'),
                            ),
                          ),
                          // Ao lado do repertório e para todo mundo: quem sugere
                          // é a equipe inteira, e quem sugeriu precisa ver o que
                          // aconteceu.
                          AppGroupRow(
                            icon: AppIcons.lightbulb,
                            title: 'Sugestões de músicas',
                            onTap: () => context.push('/equipe/sugestoes'),
                          ),
                          // Uso e Análise numa tela só, com duas abas.
                          if (canManage)
                            AppGroupRow(
                              icon: AppIcons.chartLineUp,
                              title: 'Relatórios do repertório',
                              onTap: () =>
                                  context.push('/equipe/musicas/saude'),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      AppGroup(
                        title: 'Pessoas',
                        children: [
                          AppGroupRow(
                            icon: AppIcons.users,
                            title: 'Integrantes',
                            onTap: () => context.push('/equipe/integrantes'),
                          ),
                          if (birthdays != null) birthdays,
                          if (canManage)
                            AppGroupRow(
                              icon: AppIcons.musicNote,
                              title: 'Funções',
                              onTap: () => context.push('/equipe/funcoes'),
                            ),
                          if (canManage)
                            AppGroupRow(
                              icon: AppIcons.link,
                              title: 'Convites',
                              onTap: () => context.push('/equipe/convites'),
                            ),
                        ],
                      ),
                      if (canManage) ...[
                        const SizedBox(height: AppSpacing.xl),
                        // O alvo do tour do líder: o grupo de quem monta as
                        // escalas.
                        TourTarget(
                          id: TourTargetIds.teamManage,
                          child: AppGroup(
                          title: 'Escalas',
                          children: [
                            AppGroupRow(
                              icon: AppIcons.church,
                              title: 'Cultos da igreja',
                              onTap: () => context.push('/equipe/cultos'),
                            ),
                            AppGroupRow(
                              icon: AppIcons.flag,
                              title: 'Momentos do culto',
                              onTap: () => context.push('/equipe/momentos'),
                            ),
                            AppGroupRow(
                              icon: AppIcons.listChecks,
                              title: 'Regras da escala',
                              onTap: () => context.push('/equipe/regras'),
                            ),
                            AppGroupRow(
                              icon: AppIcons.calendarX,
                              title: 'Quem não pode',
                              onTap: () =>
                                  context.push('/equipe/indisponibilidade'),
                            ),
                            AppGroupRow(
                              icon: AppIcons.scales,
                              title: 'Participação',
                              onTap: () =>
                                  context.push('/equipe/participacao'),
                            ),
                          ],
                        ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        AppGroup(
                          title: 'Configurações',
                          children: [
                            AppGroupRow(
                              icon: AppIcons.slidersHorizontal,
                              title: 'Dados da equipe',
                              onTap: () => context.push('/equipe/dados'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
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

/// A janela dos aniversários: um mês à frente. Com dois meses, numa equipe de
/// vinte pessoas, a linha resumia quatro ou cinco nomes.
const int birthdayWindowDays = 30;

/// Quem faz aniversário no próximo mês, como uma linha do grupo Pessoas — ou
/// nada, quando não há o que dizer.
///
/// **É o uso que justifica o campo existir.** Uma data de nascimento guardada e
/// nunca mostrada seria mais um telefone: coletado e esquecido. Aqui ela vira a
/// única coisa que a equipe faz com ela — lembrar de parabenizar.
///
/// O ano não aparece. Quem lê quer saber **quando**, e anunciar a idade de todo
/// mundo na tela da equipe é uma decisão que ninguém tomou.
///
/// Devolve `null` em vez de um widget vazio: a linha entra no grupo com `if`,
/// senão o [AppGroup] desenharia o divisor de uma linha que não existe.
AppGroupRow? _birthdayRow(
  BuildContext context,
  List<Member> members,
  bool canManage, {
  required String teamId,
  required String? myMembershipId,
}) {
  final comData = members.where((m) => m.birthDate != null).toList();
  final proximos = comData
      .where((m) => m.daysToBirthday! <= birthdayWindowDays)
      .toList()
    ..sort((a, b) => a.daysToBirthday!.compareTo(b.daysToBirthday!));

  if (proximos.isEmpty) {
    // A explicação só vale a pena quando ninguém preencheu **e** existe
    // alguém que poderia: com a equipe inteira sem conta, a linha viraria
    // uma cobrança impossível de atender.
    final alguemPodePreencher = members.any((m) => m.hasAccount);
    if (!canManage || comData.isNotEmpty || !alguemPodePreencher) return null;
  }

  // Só o título, como as outras linhas: quem faz aniversário (ou a
  // explicação, se ninguém preencheu) fica na folha.
  return AppGroupRow(
    icon: AppIcons.cake,
    title: 'Aniversários',
    onTap: () => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _BirthdaySheet(
        members: proximos,
        teamId: teamId,
        myMembershipId: myMembershipId,
      ),
    ),
  );
}

class _BirthdaySheet extends ConsumerWidget {
  const _BirthdaySheet({
    required this.members,
    required this.teamId,
    required this.myMembershipId,
  });

  final List<Member> members;
  final String teamId;
  final String? myMembershipId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Só pergunta pelos parabéns quando alguém faz aniversário hoje; falha
    // ou carregamento não desenham nada, e a folha continua de pé.
    final anyToday = members.any((m) => m.daysToBirthday == 0);
    final congrats = anyToday
        ? ref.watch(birthdayKudosProvider(teamId)).valueOrNull
        : null;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                0,
                AppSpacing.xl,
                AppSpacing.sm,
              ),
              child: Text(
                'Aniversários do próximo mês',
                style: theme.textTheme.titleLarge,
              ),
            ),
            if (members.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                ),
                child: Text(
                  'Ninguém informou a data ainda. Cada pessoa preenche '
                  'a sua em Perfil → Meus dados.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            for (final member in members)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                ),
                leading: AppAvatar(
                  name: member.displayName,
                  imageUrl: member.avatarUrl,
                  radius: 20,
                ),
                title: Text(
                  member.displayName,
                  style: theme.textTheme.titleSmall,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatBirthday(member.birthDate!),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (member.daysToBirthday == 0 && congrats != null)
                      _TodayCongrats(
                        member: member,
                        teamId: teamId,
                        kudos: [
                          for (final k in congrats)
                            if (k.recipientMembershipId == member.id) k,
                        ],
                        canCongratulate: member.id != myMembershipId,
                      ),
                  ],
                ),
                trailing: _CountdownLabel(days: member.daysToBirthday!),
              ),
          ],
        ),
      ),
    );
  }
}


/// Os parabéns de quem faz aniversário hoje, e o botão de dar os meus.
class _TodayCongrats extends ConsumerWidget {
  const _TodayCongrats({
    required this.member,
    required this.teamId,
    required this.kudos,
    required this.canCongratulate,
  });

  final Member member;
  final String teamId;
  final List<Kudo> kudos;
  final bool canCongratulate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final alreadySent = kudos.any((k) => k.mine);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final kudo in kudos)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              '${kudo.authorName}: ${kudo.text}',
              style: theme.textTheme.bodyMedium,
            ),
          ),
        if (canCongratulate && !alreadySent)
          TextButton.icon(
            onPressed: () => _congratulate(context, ref),
            icon: const Icon(AppIcons.cake, size: 18),
            label: const Text('Dar parabéns'),
          ),
      ],
    );
  }

  Future<void> _congratulate(BuildContext context, WidgetRef ref) async {
    final sent = await showKudoComposeSheet(
      context,
      title: 'Dar parabéns',
      sendLabel: 'Dar parabéns',
      recipients: [
        (
          id: member.id,
          name: member.displayName,
          imageUrl: member.avatarUrl,
        ),
      ],
      presets: birthdayPresets,
      hint: 'Feliz aniversário, ${member.displayName}!',
      onSend: (id, text) =>
          ref.read(kudoRepositoryProvider).congratulate(teamId, id, text),
    );
    if (sent) ref.invalidate(birthdayKudosProvider(teamId));
  }
}

/// "Hoje", "Amanhã", "em 12 dias" — a distância, não a data.
///
/// A data já está na linha de baixo. O que muda a atitude de quem lê é saber
/// se dá para deixar para depois.
class _CountdownLabel extends StatelessWidget {
  const _CountdownLabel({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (days == 0) {
      return const AppBadge(
        label: 'Hoje',
        tone: AppTone.primary,
        emphasis: BadgeEmphasis.solid,
      );
    }

    if (days == 1) {
      return const AppBadge(label: 'Amanhã', tone: AppTone.primary);
    }

    return Text(
      'em $days dias',
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
