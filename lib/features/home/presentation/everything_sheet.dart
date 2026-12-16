import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/adaptive_dialog.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../auth/application/auth_controller.dart';
import '../../team/data/team_repository.dart';
import '../../whatsapp/data/whatsapp_repository.dart';

/// Um destino da folha "Tudo no Pauta".
class EverythingItem {
  const EverythingItem({
    required this.icon,
    required this.label,
    required this.route,
    this.opensTab = false,
    this.keywords = '',
  });

  final IconData icon;
  final String label;
  final String route;

  /// A rota é uma aba da casca: troca-se com `go`, e não se empilha.
  final bool opensTab;

  /// Outras palavras que a busca aceita ("cifra" acha o Repertório).
  final String keywords;

  bool matches(String query) {
    final q = _fold(query.trim());
    if (q.isEmpty) return true;
    return _fold('$label $keywords').contains(q);
  }
}

/// Os grupos da folha, na ordem em que aparecem.
///
/// **Nenhum destino novo**: cada item abre uma tela que já existe, no Perfil, na
/// Equipe ou na Agenda. A folha é a porta curta para o que mora fundo — o
/// metrônomo dentro do Perfil, as regras da escala dentro da Equipe.
List<({String title, List<EverythingItem> items})> everythingGroups({
  required bool canManage,
  required bool whatsAppAvailable,
}) =>
    [
      (
        title: 'Minha participação',
        items: [
          const EverythingItem(
            icon: AppIcons.calendarCheck,
            label: 'Minhas escalas',
            route: '/agenda',
            opensTab: true,
            keywords: 'agenda presença confirmar',
          ),
          const EverythingItem(
            icon: AppIcons.calendarX,
            label: 'Disponibilidade',
            route: '/disponibilidade',
            keywords: 'não posso indisponível folga viagem',
          ),
          const EverythingItem(
            icon: AppIcons.handHeart,
            label: 'Elogios',
            route: '/inicio/elogios',
            keywords: 'parabéns agradecer aniversário',
          ),
          if (whatsAppAvailable)
            const EverythingItem(
              icon: AppIcons.chatCircle,
              label: 'Avisos pelo WhatsApp',
              route: '/perfil/whatsapp',
              keywords: 'zap notificação',
            ),
        ],
      ),
      (
        title: 'Músicas',
        items: const [
          EverythingItem(
            icon: AppIcons.musicNotes,
            label: 'Repertório',
            route: '/equipe/musicas',
            keywords: 'músicas cifra letra tom hino',
          ),
          EverythingItem(
            icon: AppIcons.headphones,
            label: 'Músicas novas',
            route: '/equipe/musicas?aba=novas',
            keywords: 'estudar aprender aprendizado',
          ),
          EverythingItem(
            icon: AppIcons.lightbulb,
            label: 'Sugestões',
            route: '/equipe/sugestoes',
            keywords: 'sugerir pedir música',
          ),
          EverythingItem(
            icon: AppIcons.timer,
            label: 'Metrônomo',
            route: '/perfil/metronomo',
            keywords: 'bpm andamento click compasso',
          ),
          EverythingItem(
            icon: AppIcons.calendarBlank,
            label: 'Escalas no calendário',
            route: '/perfil/calendario',
            keywords: 'google agenda iphone ics assinar link',
          ),
        ],
      ),
      (
        title: 'Equipe',
        items: const [
          EverythingItem(
            icon: AppIcons.calendarBlank,
            label: 'Agenda',
            route: '/agenda',
            opensTab: true,
            keywords: 'mês calendário escalas eventos',
          ),
          EverythingItem(
            icon: AppIcons.users,
            label: 'Integrantes',
            route: '/equipe/integrantes',
            keywords: 'pessoas membros aniversário',
          ),
        ],
      ),
      if (canManage)
        (
          title: 'Liderança',
          items: const [
            EverythingItem(
              icon: AppIcons.church,
              label: 'Cultos',
              route: '/equipe/cultos',
              keywords: 'igreja horários grade semana',
            ),
            EverythingItem(
              icon: AppIcons.listChecks,
              label: 'Regras da escala',
              route: '/equipe/regras',
              keywords: 'juntos separados máximo',
            ),
            EverythingItem(
              icon: AppIcons.calendarX,
              label: 'Quem não pode',
              route: '/equipe/indisponibilidade',
              keywords: 'indisponibilidade ausência',
            ),
            EverythingItem(
              icon: AppIcons.scales,
              label: 'Participação',
              route: '/equipe/participacao',
              keywords: 'relatório quem mais serviu',
            ),
            EverythingItem(
              icon: AppIcons.thermometer,
              label: 'Avaliar escalas',
              route: '/equipe/avaliacoes',
              keywords: 'avaliação nota culto termômetro',
            ),
            EverythingItem(
              icon: AppIcons.musicNote,
              label: 'Funções',
              route: '/equipe/funcoes',
              keywords: 'instrumentos vocal',
            ),
            EverythingItem(
              icon: AppIcons.link,
              label: 'Convites',
              route: '/equipe/convites',
              keywords: 'código entrar',
            ),
            EverythingItem(
              icon: AppIcons.flag,
              label: 'Momentos',
              route: '/equipe/momentos',
              keywords: 'culto ofertas ceia abertura',
            ),
            EverythingItem(
              icon: AppIcons.chartLineUp,
              label: 'Relatórios',
              route: '/equipe/musicas/saude',
              keywords: 'repertório uso análise músicas',
            ),
          ],
        ),
      (
        title: 'Ajuda e conta',
        items: const [
          EverythingItem(
            icon: AppIcons.question,
            label: 'Ajuda',
            route: '/perfil/ajuda',
            keywords: 'dúvida perguntas tour conhecer',
          ),
          EverythingItem(
            icon: AppIcons.robot,
            label: 'Assistentes de IA',
            route: '/perfil/assistentes',
            keywords: 'claude chatgpt mcp',
          ),
          EverythingItem(
            icon: AppIcons.identificationBadge,
            label: 'Meus dados',
            route: '/perfil/dados',
            keywords: 'nome email foto nascimento',
          ),
          EverythingItem(
            icon: AppIcons.lock,
            label: 'Alterar senha',
            route: '/perfil/senha',
            keywords: 'segurança',
          ),
        ],
      ),
    ];

/// Abre a folha "Tudo no Pauta".
Future<void> showEverythingSheet(BuildContext context) {
  return showAdaptiveSheet<void>(
    context: context,
    // Por cima da barra inferior: a folha é do app inteiro, não da aba.
    useRootNavigator: true,
    builder: (_) => const _EverythingSheet(),
  );
}

class _EverythingSheet extends ConsumerStatefulWidget {
  const _EverythingSheet();

  @override
  ConsumerState<_EverythingSheet> createState() => _EverythingSheetState();
}

class _EverythingSheetState extends ConsumerState<_EverythingSheet> {
  String _query = '';

  void _open(EverythingItem item) {
    // O endereço vem antes de fechar: o `context` da folha some com ela.
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    item.opensTab ? router.go(item.route) : router.push(item.route);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final auth = ref.watch(authControllerProvider);
    final teamId = ref.watch(activeTeamIdProvider);
    final canManage =
        auth.teams.where((t) => t.teamId == teamId).firstOrNull?.canManage ??
            false;
    final whatsApp = ref.watch(whatsAppLinkProvider).valueOrNull;

    final groups = [
      for (final group in everythingGroups(
        canManage: canManage,
        whatsAppAvailable: whatsApp?.available ?? false,
      ))
        (
          title: group.title,
          items: group.items.where((i) => i.matches(_query)).toList(),
        ),
    ].where((g) => g.items.isNotEmpty).toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          0,
          AppSpacing.screenPadding,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Tudo no Pauta', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            TextField(
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'O que você procura?',
                prefixIcon: Icon(AppIcons.magnifyingGlass),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              child: groups.isEmpty
                  ? Padding(
                      padding:
                          const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                      child: Text(
                        'Nada encontrado para "$_query".',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        for (final group in groups) ...[
                          Padding(
                            padding: const EdgeInsets.only(
                              top: AppSpacing.lg,
                              bottom: AppSpacing.sm,
                            ),
                            child: Semantics(
                              header: true,
                              child: Text(
                                group.title.toUpperCase(),
                                style: AppTypography.eyebrow(context)
                                    .copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ),
                          ),
                          GridView(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              // Quatro só com folga: num celular estreito a
                              // coluna não comporta "Disponibilidade" inteira.
                              crossAxisCount:
                                  MediaQuery.sizeOf(context).width >= 440
                                      ? 4
                                      : 3,
                              mainAxisSpacing: AppSpacing.xs,
                              crossAxisSpacing: AppSpacing.xs,
                              mainAxisExtent: _EverythingButton.height(context),
                            ),
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            children: [
                              for (final item in group.items)
                                _EverythingButton(
                                  item: item,
                                  onTap: () => _open(item),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EverythingButton extends StatelessWidget {
  const _EverythingButton({required this.item, required this.onTap});

  final EverythingItem item;
  final VoidCallback onTap;

  /// O ícone e duas linhas de nome, na escala de texto de quem lê: com a
  /// proporção fixa, a fonte maior (12/2026) estourava o fundo do botão.
  static double height(BuildContext context) {
    final label = Theme.of(context).textTheme.labelMedium!;
    final line =
        MediaQuery.textScalerOf(context).scale(label.fontSize!) * label.height!;
    return AppSpacing.xs * 3 + 48 + line * 2 + 1;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      button: true,
      label: item.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Icon(item.icon, size: 22, color: scheme.primary),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                item.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Minúsculas e sem acento, para "musica" achar "Músicas".
String _fold(String text) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const to = 'aaaaaeeeeiiiiooooouuuuc';
  final lower = text.toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    final index = from.indexOf(char);
    buffer.write(index == -1 ? char : to[index]);
  }
  return buffer.toString();
}
