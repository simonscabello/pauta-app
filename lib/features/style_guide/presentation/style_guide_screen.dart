import 'package:flutter/material.dart';

import '../../../core/responsive/app_breakpoints.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_avatar_stack.dart';
import '../../../shared/widgets/app_badge.dart';
import '../../../shared/widgets/app_brand_mark.dart';
import '../../../shared/widgets/app_button_styles.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_choice_bar.dart';
import '../../../shared/widgets/app_date_badge.dart';
import '../../../shared/widgets/app_detail_header.dart';
import '../../../shared/widgets/app_fact_list.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_hero_card.dart';
import '../../../shared/widgets/app_labeled_field.dart';
import '../../../shared/widgets/app_month_grid.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_options_sheet.dart';
import '../../../shared/widgets/app_picker_field.dart';
import '../../../shared/widgets/app_skeleton.dart';
import '../../../shared/widgets/app_states.dart';
import '../../../shared/widgets/app_submit_button.dart';
import '../../../shared/widgets/brand_avatar.dart';
import '../../../shared/widgets/cache_stamp_banner.dart';
import '../../../shared/widgets/on_leave_badge.dart';
import '../../../shared/widgets/position_icon.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/unavailable_badge.dart';
import '../../../shared/widgets/you_highlight.dart';

/// Style guide: os componentes de `shared/widgets` e os tokens de
/// `core/theme`, desenhados de verdade — por isso nunca fica desatualizado.
///
/// Rota pública `/componentes`, sem dados de ninguém: tudo aqui é exemplo.
class StyleGuideScreen extends StatefulWidget {
  const StyleGuideScreen({super.key});

  @override
  State<StyleGuideScreen> createState() => _StyleGuideScreenState();
}

/// Uma seção da página: aparece no índice e no corpo.
typedef _Section = ({
  String group,
  String title,
  String api,
  List<Widget> Function(BuildContext context) build,
});

class _StyleGuideScreenState extends State<StyleGuideScreen> {
  bool? _dark; // null = segue o tema do app
  String _choice = 'dia';
  bool _loading = false;
  final _keys = <String, GlobalKey>{};

  /// A coluna dos exemplos: a largura em que os componentes vivem no app.
  static const double _columnWidth = 760;
  static const double _indexWidth = 208;

  @override
  Widget build(BuildContext context) {
    final dark = _dark ?? Theme.of(context).brightness == Brightness.dark;
    return Theme(
      data: dark ? AppTheme.dark : AppTheme.light,
      child: Builder(builder: (context) => _page(context, dark)),
    );
  }

  Widget _page(BuildContext context, bool dark) {
    final sections = _sections();
    final wide = AppBreakpoints.of(context).isDesktop;
    final body = ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.xl,
        AppSpacing.screenPadding,
        AppSpacing.fabClearance,
      ),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _columnWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _intro(context),
                for (var i = 0; i < sections.length; i++)
                  _section(context, sections[i], first: i == 0),
              ],
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Componentes do Pauta'),
        actions: [
          IconButton(
            tooltip: dark ? 'Ver no tema claro' : 'Ver no tema escuro',
            icon: Icon(
              dark ? AppIcons.sun : AppIcons.moon,
            ),
            onPressed: () => setState(() => _dark = !dark),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _index(context, sections),
                VerticalDivider(
                  width: 1,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                Expanded(child: body),
              ],
            )
          : body,
    );
  }

  // --- Estrutura ---

  Widget _intro(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Text(
        'Os tokens de core/theme e os componentes de shared/widgets, '
        'desenhados pelo próprio app. O que aparece aqui é o que está no '
        'código hoje. Troque o tema no canto da barra.',
        style: theme.textTheme.bodyLarge
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }

  Widget _index(BuildContext context, List<_Section> sections) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: _indexWidth,
      child: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xl,
        ),
        children: [
          for (final (i, s) in sections.indexed) ...[
            if (i == 0 || sections[i - 1].group != s.group) ...[
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  i == 0 ? 0 : AppSpacing.xl,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Text(
                  s.group,
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
            InkWell(
              borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
              onTap: () => _jumpTo(s.title),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Text(s.title, style: theme.textTheme.bodyMedium),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _jumpTo(String title) {
    final target = _keys[title]?.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _section(BuildContext context, _Section s, {required bool first}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      key: _keys.putIfAbsent(s.title, GlobalKey.new),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!first) ...[
          const SizedBox(height: AppSpacing.xxl),
          Divider(height: 1, color: scheme.outlineVariant),
          const SizedBox(height: AppSpacing.xxl),
        ],
        Text(s.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          s.api,
          style: theme.textTheme.bodySmall
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.xl),
        ...s.build(context),
      ],
    );
  }

  /// Um exemplo rotulado dentro da seção.
  Widget _specimen(
    BuildContext context,
    String label,
    Widget child, {
    double? maxWidth,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.md),
          if (maxWidth == null)
            child
          else
            // Ocupa a coluna até o teto: o componente tem a largura que tem no app.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: SizedBox(width: double.infinity, child: child),
            ),
        ],
      ),
    );
  }

  Widget _row(List<Widget> children, {double spacing = AppSpacing.sm}) {
    return Wrap(
      spacing: spacing,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }

  // --- Conteúdo ---

  List<_Section> _sections() => [
        (
          group: 'Fundamentos',
          title: 'Marca',
          api: 'AppBrandMark · AppBrandLockup · BrandAvatar',
          build: (c) => [
                _specimen(
                  c,
                  'Ícone e assinatura',
                  _row(
                    const [AppBrandMark(), AppBrandLockup()],
                    spacing: AppSpacing.xl,
                  ),
                ),
                _specimen(
                  c,
                  'Avatares da marca, no lugar da inicial',
                  _row([
                    for (final name in BrandAvatar.names)
                      Tooltip(
                        message: name,
                        child: BrandAvatar(name: name, size: 40),
                      ),
                  ]),
                ),
              ],
        ),
        (
          group: 'Fundamentos',
          title: 'Cores',
          api: 'AppColors · Theme.of(context).colorScheme',
          build: _colors,
        ),
        (
          group: 'Fundamentos',
          title: 'Tons de estado',
          api: 'AppTone · AppStatusColors.of(context).resolve',
          build: (c) => [_toneSwatches(c)],
        ),
        (
          group: 'Fundamentos',
          title: 'Tipografia',
          api: 'Nunito · textTheme · AppTypography',
          build: (c) => [_typeScale(c)],
        ),
        (
          group: 'Fundamentos',
          title: 'Espaçamento e raios',
          api: 'AppSpacing',
          build: _spacing,
        ),
        (
          group: 'Componentes',
          title: 'Botões',
          api: 'FilledButton · OutlinedButton · TextButton · '
              'AppButtonStyles · AppSubmitButton',
          build: (c) => [
                _specimen(
                  c,
                  'Um botão cheio por tela; o resto é contornado ou texto',
                  _row([
                    FilledButton(
                      onPressed: () {},
                      child: const Text('Publicar escala'),
                    ),
                    OutlinedButton(
                      onPressed: () {},
                      child: const Text('Duplicar'),
                    ),
                    TextButton(onPressed: () {}, child: const Text('Reabrir')),
                    const FilledButton(
                      onPressed: null,
                      child: Text('Desabilitado'),
                    ),
                  ]),
                ),
                _specimen(
                  c,
                  'Compactos, dentro de linha ou cartão',
                  _row([
                    FilledButton(
                      style: AppButtonStyles.compact,
                      onPressed: () {},
                      child: const Text('Convidar'),
                    ),
                    TextButton(
                      style: AppButtonStyles.compactText,
                      onPressed: () {},
                      child: const Text('Ver todas'),
                    ),
                  ]),
                ),
                _specimen(
                  c,
                  'Envio de formulário (toque para ver o carregando)',
                  AppSubmitButton(
                    label: 'Salvar',
                    icon: AppIcons.check,
                    loading: _loading,
                    onPressed: () async {
                      setState(() => _loading = true);
                      await Future<void>.delayed(const Duration(seconds: 2));
                      if (mounted) setState(() => _loading = false);
                    },
                  ),
                  maxWidth: AppSpacing.formMaxWidth,
                ),
              ],
        ),
        (
          group: 'Componentes',
          title: 'Selos',
          api: 'AppBadge · OnLeaveBadge · UnavailableBadge',
          build: (c) => [
                _specimen(
                  c,
                  'Suave',
                  _row([
                    for (final tone in AppTone.values)
                      AppBadge(label: tone.name, tone: tone),
                  ]),
                ),
                _specimen(
                  c,
                  'Cheio',
                  _row([
                    for (final tone in AppTone.values)
                      AppBadge(
                        label: tone.name,
                        tone: tone,
                        emphasis: BadgeEmphasis.solid,
                      ),
                  ]),
                ),
                _specimen(
                  c,
                  'Com ícone, e os selos de pessoa',
                  _row(const [
                    AppBadge(
                      label: 'Rascunho',
                      icon: AppIcons.pencilSimple,
                      tone: AppTone.warning,
                    ),
                    OnLeaveBadge(until: '20/12'),
                    UnavailableBadge(reason: 'Viagem'),
                  ]),
                ),
              ],
        ),
        (
          group: 'Componentes',
          title: 'Cartões',
          api: 'AppCard (CardSurface) · AppHeroCard · HeroActionButton',
          build: (c) => [
                for (final (surface, note) in const [
                  (CardSurface.plain, 'O padrão: cor e fio, sem sombra'),
                  (CardSurface.sunken, 'Bloco de apoio, rebaixado'),
                  (CardSurface.floating, 'Só o que paira sobre o conteúdo'),
                ])
                  _specimen(
                    c,
                    'CardSurface.${surface.name}',
                    AppCard(
                      surface: surface,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      onTap: () {},
                      child: Text(note),
                    ),
                    maxWidth: AppSpacing.contentMaxWidth,
                  ),
                _specimen(
                  c,
                  'A manchete: a próxima escala',
                  AppHeroCard(
                    onTap: () {},
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DOMINGO · 09:00',
                          style: AppTypography.eyebrow(c)
                              .copyWith(color: AppColors.onHeroVariant),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Você, guitarra',
                          style: Theme.of(c)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(color: AppColors.onHero),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        HeroActionButton(label: 'Ver escala', onPressed: () {}),
                      ],
                    ),
                  ),
                  maxWidth: AppSpacing.contentMaxWidth,
                ),
              ],
        ),
        (
          group: 'Componentes',
          title: 'Listas',
          api: 'SectionHeader · AppGroup · AppGroupRow',
          build: (c) => [
                _specimen(
                  c,
                  'Lista curta num grupo só',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader(
                        title: 'Pessoas',
                        subtitle: 'Cabeçalho de seção',
                      ),
                      AppGroup(
                        title: 'Equipe',
                        children: [
                          AppGroupRow(
                            title: 'Integrantes',
                            subtitle: '14 pessoas',
                            icon: AppIcons.users,
                            onTap: () {},
                          ),
                          AppGroupRow(
                            title: 'Funções',
                            icon: AppIcons.pianoKeys,
                            onTap: () {},
                          ),
                          AppGroupRow(
                            title: 'Sair da equipe',
                            icon: AppIcons.signOut,
                            tone: AppTone.danger,
                            onTap: () {},
                          ),
                        ],
                      ),
                    ],
                  ),
                  maxWidth: AppSpacing.contentMaxWidth,
                ),
              ],
        ),
        (
          group: 'Componentes',
          title: 'Detalhe',
          api: 'AppDetailHeader · DetailMetaLine · AppFactList · '
              'YouHighlight · PositionIcon',
          build: (c) => [
                _specimen(
                  c,
                  'Cabeçalho e fatos da escala',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AppDetailHeader(
                        overline: 'Escala',
                        title: 'Domingo, 13 de dezembro',
                        badges: [
                          AppBadge(label: 'Publicada', tone: AppTone.success),
                        ],
                        lines: [
                          DetailMetaLine(
                            icon: AppIcons.clock,
                            text: 'Culto 09:00 e 19:00',
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppFactList(
                        facts: [
                          const AppFact(
                            label: 'Ensaio',
                            value: 'Sábado, 19:00',
                            icon: AppIcons.calendarBlank,
                          ),
                          AppFact(
                            label: 'Ministrante',
                            value: 'Samuel',
                            icon: AppIcons.microphone,
                            highlight: true,
                            status: 'Confirmou',
                            onTap: () {},
                          ),
                        ],
                      ),
                    ],
                  ),
                  maxWidth: AppSpacing.contentMaxWidth,
                ),
                _specimen(
                  c,
                  'Você na escala',
                  const YouHighlight(positionNames: ['Guitarra', 'Back vocal']),
                  maxWidth: AppSpacing.contentMaxWidth,
                ),
                _specimen(
                  c,
                  'Ícones de função',
                  _row(
                    [
                      for (final name in const [
                        'Guitarra',
                        'Bateria',
                        'Teclado',
                        'Vocal',
                        'Som',
                      ])
                        Tooltip(
                          message: name,
                          child: PositionIcon(name, size: 24),
                        ),
                    ],
                    spacing: AppSpacing.lg,
                  ),
                ),
              ],
        ),
        (
          group: 'Componentes',
          title: 'Campos',
          api: 'AppLabeledField · AppPickerField · AppChoiceBar',
          build: (c) => [
                _specimen(
                  c,
                  'Texto',
                  const AppLabeledField(
                    label: 'Título',
                    child: TextField(),
                  ),
                  maxWidth: AppSpacing.formMaxWidth,
                ),
                _specimen(
                  c,
                  'Campo que abre um seletor — preenchido e vazio',
                  Column(
                    children: [
                      AppPickerField(
                        label: 'Tom',
                        value: 'G',
                        icon: AppIcons.musicNote,
                        onTap: () {},
                        onClear: () {},
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppPickerField(
                        label: 'Data',
                        value: null,
                        placeholder: 'Escolher',
                        onTap: () {},
                      ),
                    ],
                  ),
                  maxWidth: AppSpacing.formMaxWidth,
                ),
                _specimen(
                  c,
                  'Escolha entre poucas opções',
                  AppChoiceBar<String>(
                    options: const [
                      AppChoice(value: 'dia', label: 'Por dia'),
                      AppChoice(value: 'culto', label: 'Por culto'),
                    ],
                    value: _choice,
                    onChanged: (v) => setState(() => _choice = v),
                  ),
                ),
              ],
        ),
        (
          group: 'Componentes',
          title: 'Datas',
          api: 'AppDateBadge · AppMonthGrid',
          build: (c) => [
                _specimen(
                  c,
                  'Normal, sobre você e proposta',
                  _row(
                    const [
                      AppDateBadge(weekday: 'DOM', day: '13'),
                      AppDateBadge(
                        weekday: 'DOM',
                        day: '20',
                        tone: DateBadgeTone.primary,
                      ),
                      AppDateBadge(
                        weekday: 'QUI',
                        day: '24',
                        tone: DateBadgeTone.muted,
                      ),
                    ],
                    spacing: AppSpacing.md,
                  ),
                ),
                _specimen(
                  c,
                  'Grade do mês, com marcas e dia escolhido',
                  _monthGrid(),
                  maxWidth: AppSpacing.formMaxWidth,
                ),
              ],
        ),
        (
          group: 'Componentes',
          title: 'Pessoas',
          api: 'AppAvatar · AppAvatarStack',
          build: (c) => [
                _specimen(
                  c,
                  'Avatar em dois tamanhos e a pilha',
                  _row(
                    [
                      const AppAvatar(name: 'Maria Souza'),
                      const AppAvatar(name: 'João', radius: 28),
                      AppAvatarStack(
                        people: const [
                          (name: 'Ana', imageUrl: null),
                          (name: 'Bruno', imageUrl: null),
                          (name: 'Carla', imageUrl: null),
                          (name: 'Davi', imageUrl: null),
                          (name: 'Elisa', imageUrl: null),
                        ],
                        ringColor: Theme.of(c).colorScheme.surface,
                      ),
                    ],
                    spacing: AppSpacing.lg,
                  ),
                ),
              ],
        ),
        (
          group: 'Retorno',
          title: 'Avisos',
          api: 'AppNotice · CacheStampBanner',
          build: (c) => [
                _specimen(
                  c,
                  'Aviso dentro do fluxo',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (tone, text) in const [
                        (AppTone.info, 'Todo mundo da escala já tem conta.'),
                        (AppTone.success, 'Escala publicada para a equipe.'),
                        (AppTone.warning, 'Falta o tom de duas músicas.'),
                      ]) ...[
                        AppNotice(tone: tone, message: text),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      const AppNotice(
                        tone: AppTone.danger,
                        title: 'Não foi possível salvar',
                        message: 'Verifique a conexão e tente de novo.',
                      ),
                    ],
                  ),
                  maxWidth: AppSpacing.contentMaxWidth,
                ),
                _specimen(
                  c,
                  'Conteúdo guardado no aparelho',
                  CacheStampBanner(cachedAt: DateTime.now()),
                  maxWidth: AppSpacing.contentMaxWidth,
                ),
              ],
        ),
        (
          group: 'Retorno',
          title: 'Estados da tela',
          api: 'AppEmptyState · AppErrorState · AppLoading · AppSkeleton',
          build: (c) => [
                _specimen(
                  c,
                  'Vazio',
                  AppCard(
                    child: AppEmptyState(
                      icon: AppIcons.musicNotes,
                      title: 'Nenhuma música ainda',
                      message: 'Cadastre a primeira do repertório.',
                      actionLabel: 'Nova música',
                      onAction: () {},
                    ),
                  ),
                  maxWidth: AppSpacing.contentMaxWidth,
                ),
                _specimen(
                  c,
                  'Erro',
                  AppCard(
                    child: AppErrorState(
                      message: 'Verifique a conexão e tente de novo.',
                      onRetry: () {},
                    ),
                  ),
                  maxWidth: AppSpacing.contentMaxWidth,
                ),
                _specimen(
                  c,
                  'Carregando e skeleton',
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 96,
                        child: AppLoading(message: 'Carregando…'),
                      ),
                      SizedBox(height: AppSpacing.md),
                      AppSkeleton(height: 18, width: 220),
                      SizedBox(height: AppSpacing.sm),
                      AppSkeleton(height: 18),
                    ],
                  ),
                  maxWidth: AppSpacing.contentMaxWidth,
                ),
              ],
        ),
        (
          group: 'Retorno',
          title: 'Snackbar, diálogo e folha',
          api: 'showAppSnackBar · showConfirmDialog · showAppOptionsSheet',
          build: (c) => [
                _specimen(
                  c,
                  'Toque para abrir',
                  _row([
                    for (final (tone, text) in const [
                      (AppTone.success, 'Escala salva.'),
                      (AppTone.info, 'Convite copiado.'),
                      (AppTone.danger, 'Não foi possível carregar.'),
                    ])
                      OutlinedButton(
                        onPressed: () => showAppSnackBar(c, text, tone: tone),
                        child: Text('Snackbar ${tone.name}'),
                      ),
                    OutlinedButton(
                      onPressed: () => showConfirmDialog(
                        c,
                        title: 'Excluir rascunho?',
                        message: 'A escala some para toda a liderança.',
                        confirmLabel: 'Excluir rascunho',
                        destructive: true,
                      ),
                      child: const Text('Diálogo'),
                    ),
                    OutlinedButton(
                      onPressed: () => showAppOptionsSheet<String>(
                        context: c,
                        title: 'Gênero',
                        selected: 'louvor',
                        options: const [
                          AppOption(value: 'louvor', label: 'Louvor'),
                          AppOption(
                            value: 'hino',
                            label: 'Hino',
                            subtitle: 'Do hinário',
                          ),
                        ],
                      ),
                      child: const Text('Folha de opções'),
                    ),
                  ]),
                ),
              ],
        ),
      ];

  // --- Fundamentos ---

  List<Widget> _colors(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return [
      _specimen(
        context,
        'Marca — iguais nos dois temas',
        _swatches(context, const [
          ('Cobalto', AppColors.brandCobalt, Colors.white),
          ('Cobalto profundo', AppColors.brandDeepCobalt, Colors.white),
          ('Tinta', AppColors.brandInk, AppColors.brandSoft),
          ('Suave', AppColors.brandSoft, AppColors.brandInk),
          ('Lima', AppColors.brandLime, AppColors.brandInk),
        ]),
      ),
      _specimen(
        context,
        'Primário, secundário e atenção',
        _swatches(context, [
          ('primary', s.primary, s.onPrimary),
          ('primaryContainer', s.primaryContainer, s.onPrimaryContainer),
          ('secondary', s.secondary, s.onSecondary),
          ('secondaryContainer', s.secondaryContainer, s.onSecondaryContainer),
          ('tertiary', s.tertiary, s.onTertiary),
          ('tertiaryContainer', s.tertiaryContainer, s.onTertiaryContainer),
          ('error', s.error, s.onError),
          ('errorContainer', s.errorContainer, s.onErrorContainer),
        ]),
      ),
      _specimen(
        context,
        'Superfícies — da página ao mais alto',
        _swatches(context, [
          ('surface · página', s.surface, s.onSurface),
          ('lowest · cartão', s.surfaceContainerLowest, s.onSurface),
          ('low · campo', s.surfaceContainerLow, s.onSurface),
          ('container', s.surfaceContainer, s.onSurface),
          ('high', s.surfaceContainerHigh, s.onSurface),
          ('highest', s.surfaceContainerHighest, s.onSurface),
          ('inverseSurface', s.inverseSurface, s.onInverseSurface),
        ]),
      ),
      _specimen(
        context,
        'Texto e bordas',
        _swatches(context, [
          ('onSurface', s.onSurface, s.surface),
          ('onSurfaceVariant', s.onSurfaceVariant, s.surface),
          ('outline · controle', s.outline, s.surface),
          ('outlineVariant · fio', s.outlineVariant, s.onSurface),
        ]),
      ),
    ];
  }

  Widget _swatches(BuildContext context, List<(String, Color, Color)> colors) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.lg,
      children: [
        for (final (name, color, on) in colors)
          SizedBox(
            width: 136,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 64,
                  alignment: Alignment.bottomLeft,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Text(
                    'Aa',
                    style: theme.textTheme.titleSmall?.copyWith(color: on),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  name,
                  style: theme.textTheme.labelMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  _hex(color),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontFeatures: AppTypography.tabular,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _toneSwatches(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = AppStatusColors.of(context);
    final theme = Theme.of(context);
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: [
        for (final tone in AppTone.values)
          Builder(
            builder: (context) {
              final p = status.resolve(tone, scheme);
              return Container(
                width: 112,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: p.container,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tone.name,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(color: p.onContainer),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: p.foreground,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusXs),
                      ),
                      child: Text(
                        _hex(p.foreground),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: p.onForeground,
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _typeScale(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final styles = <(String, TextStyle?)>[
      ('displaySmall', t.displaySmall),
      ('headlineLarge', t.headlineLarge),
      ('headlineMedium', t.headlineMedium),
      ('headlineSmall', t.headlineSmall),
      ('titleLarge', t.titleLarge),
      ('titleMedium', t.titleMedium),
      ('titleSmall', t.titleSmall),
      ('bodyLarge', t.bodyLarge),
      ('bodyMedium', t.bodyMedium),
      ('bodySmall', t.bodySmall),
      ('labelLarge', t.labelLarge),
      ('labelMedium', t.labelMedium),
      ('labelSmall', t.labelSmall),
      ('eyebrow', AppTypography.eyebrow(context)),
      ('time', AppTypography.time(context)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (name, style) in styles)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                SizedBox(
                  width: 128,
                  child: Text(
                    name,
                    style: t.labelMedium?.copyWith(color: muted),
                  ),
                ),
                SizedBox(
                  width: 72,
                  child: Text(
                    '${style?.fontSize?.toStringAsFixed(0)} · '
                    'w${style?.fontWeight?.value}',
                    style: t.bodySmall?.copyWith(
                      color: muted,
                      fontFeatures: AppTypography.tabular,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    name == 'time'
                        ? '09:00'
                        : name == 'eyebrow'
                            ? 'DOMINGO · 09:00'
                            : 'Domingo 09h — você, guitarra',
                    style: style,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _spacing(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final label = t.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
      fontFeatures: AppTypography.tabular,
    );
    const steps = [
      ('xs', AppSpacing.xs),
      ('sm', AppSpacing.sm),
      ('md', AppSpacing.md),
      ('lg', AppSpacing.lg),
      ('xl', AppSpacing.xl),
      ('xxl', AppSpacing.xxl),
      ('xxxl', AppSpacing.xxxl),
    ];
    const radii = [
      ('radiusXs', AppSpacing.radiusXs),
      ('radiusSm', AppSpacing.radiusSm),
      ('radiusMd', AppSpacing.radiusMd),
      ('radiusLg', AppSpacing.radiusLg),
      ('radiusXl', AppSpacing.radiusXl),
    ];
    const layout = [
      ('screenPadding', AppSpacing.screenPadding),
      ('touchTarget', AppSpacing.touchTarget),
      ('buttonHeight', AppSpacing.buttonHeight),
      ('compactButtonHeight', AppSpacing.compactButtonHeight),
      ('fabClearance', AppSpacing.fabClearance),
      ('formMaxWidth', AppSpacing.formMaxWidth),
      ('contentMaxWidth', AppSpacing.contentMaxWidth),
    ];
    return [
      _specimen(
        context,
        'Escala de espaço, em tamanho real',
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (name, value) in steps)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: [
                    SizedBox(
                      width: 72,
                      child: Text('$name ${value.toInt()}', style: label),
                    ),
                    Container(
                      width: value,
                      height: value,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        border: Border.all(color: scheme.primary),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      _specimen(
        context,
        'Raios',
        _row(
          [
            for (final (name, value) in radii)
              Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(value),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text('$name ${value.toInt()}', style: label),
                ],
              ),
          ],
          spacing: AppSpacing.lg,
        ),
      ),
      _specimen(
        context,
        'Medidas de tela',
        Wrap(
          spacing: AppSpacing.xl,
          runSpacing: AppSpacing.sm,
          children: [
            for (final (name, value) in layout)
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '$name ', style: t.labelMedium),
                    TextSpan(text: '${value.toInt()}', style: label),
                  ],
                ),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _monthGrid() {
    final now = DateTime.now();
    return AppMonthGrid(
      month: DateTime(now.year, now.month),
      today: DateTime(now.year, now.month, now.day),
      keyPrefix: 'style-guide',
      onTap: (_) {},
      describe: (day) => AppMonthDay(
        selected: day.day == 13,
        marks: day.weekday == DateTime.sunday ? 2 : (day.day == 10 ? 1 : 0),
        markTone: day.day == 10 ? AppTone.warning : AppTone.primary,
      ),
    );
  }

  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}
