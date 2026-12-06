import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/responsive/adaptive_dialog.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_choice_bar.dart';
import '../../../shared/widgets/app_content_width.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_options_sheet.dart';
import '../../../shared/widgets/app_picker_field.dart';
import '../../../shared/widgets/app_primary_action.dart';
import '../../../shared/widgets/app_skeleton.dart';
import '../../../shared/widgets/app_states.dart';
import '../../../shared/widgets/app_submit_button.dart';
import '../data/team_repository.dart';
import '../domain/team_models.dart';

/// Regras da escala: o que quem lidera sabe da equipe e o cadastro não diz —
/// quem vai junto, quem nunca fica na mesma escala e quem serve no máximo N
/// vezes no mês. O Copiloto de Escalas e os Sugeridos seguem as regras;
/// escalar à mão continua livre, e a proposta avisa quando uma troca quebra
/// uma delas.
class ScheduleRulesScreen extends ConsumerWidget {
  const ScheduleRulesScreen({super.key, required this.teamId});

  final String teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(scheduleRulesProvider(teamId));
    final theme = Theme.of(context);

    final nova = AppPrimaryAction(
      label: 'Nova regra',
      icon: Icons.add_rounded,
      onPressed: () => _openEditor(context, ref),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Regras da escala'),
        actions: [
          if (nova.headerAction(context) case final acao?) acao,
        ],
      ),
      floatingActionButton: nova.fab(context),
      body: SafeArea(
        top: false,
        child: AppContentWidth.reading(
          child: rules.when(
            loading: () => const AppListSkeleton(itemCount: 4),
            error: (error, _) => AppErrorState(
              message: error is ApiException
                  ? error.message
                  : 'Não foi possível carregar as regras da escala.',
              onRetry: () => ref.invalidate(scheduleRulesProvider(teamId)),
            ),
            data: (list) => ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenPadding,
                AppSpacing.lg,
                AppSpacing.screenPadding,
                AppSpacing.fabClearance,
              ),
              children: [
                Text(
                  'O que você sabe da equipe e o cadastro não diz. O copiloto '
                  'e os sugeridos seguem estas regras; escalar à mão continua '
                  'livre.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (list.isEmpty)
                  AppEmptyState(
                    icon: Icons.rule_rounded,
                    title: 'Nenhuma regra ainda',
                    message: 'Exemplos: duas vozes que não cantam juntas, '
                        'quem está aprendendo e só vai com outra pessoa, ou '
                        'alguém que pode servir no máximo duas vezes no mês.',
                    actionLabel: 'Nova regra',
                    onAction: () => _openEditor(context, ref),
                  )
                else
                  AppGroup(
                    children: [
                      for (final rule in list)
                        AppGroupRow(
                          icon: _iconOf(rule.kind),
                          title: rule.people,
                          subtitle: rule.description,
                          trailing: Icon(
                            Icons.delete_outline_rounded,
                            color: theme.colorScheme.onSurfaceVariant,
                            semanticLabel: 'Apagar',
                          ),
                          showChevron: false,
                          onTap: () => _delete(context, ref, rule),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openEditor(BuildContext context, WidgetRef ref) async {
    final saved = await showAdaptiveSheet<bool>(
      context: context,
      maxWidth: 480,
      builder: (_) => _RuleEditorSheet(teamId: teamId),
    );
    if (saved == true) ref.invalidate(scheduleRulesProvider(teamId));
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    ScheduleRule rule,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Apagar a regra?',
      message: '${rule.people}: ${rule.description.toLowerCase()}. '
          'As escalas que já existem não mudam.',
      confirmLabel: 'Apagar regra',
      cancelLabel: 'Manter',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(teamRepositoryProvider).deleteScheduleRule(teamId, rule.id);
      ref.invalidate(scheduleRulesProvider(teamId));
    } on ApiException catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, error.message, tone: AppTone.danger);
      }
    }
  }
}

IconData _iconOf(ScheduleRuleKind kind) => switch (kind) {
      ScheduleRuleKind.together => Icons.people_alt_outlined,
      ScheduleRuleKind.apart => Icons.call_split_rounded,
      ScheduleRuleKind.maxPerMonth => Icons.event_repeat_rounded,
    };

class _RuleEditorSheet extends ConsumerStatefulWidget {
  const _RuleEditorSheet({required this.teamId});

  final String teamId;

  @override
  ConsumerState<_RuleEditorSheet> createState() => _RuleEditorSheetState();
}

class _RuleEditorSheetState extends ConsumerState<_RuleEditorSheet> {
  ScheduleRuleKind _kind = ScheduleRuleKind.apart;
  Member? _first;
  Member? _second;
  int _max = 2;
  bool _saving = false;
  String? _error;

  bool get _pair => _kind != ScheduleRuleKind.maxPerMonth;

  Future<void> _pick(List<Member> members, {required bool second}) async {
    final other = second ? _first : _second;
    final choice = await showAppOptionsSheet<Member?>(
      context: context,
      title: second ? 'Com quem' : 'Quem',
      selected: second ? _second : _first,
      options: [
        for (final m in members)
          if (!_pair || m.id != other?.id)
            AppOption(value: m, label: m.displayName),
      ],
    );
    if (choice == null || !mounted) return;
    setState(() {
      if (second) {
        _second = choice.value;
      } else {
        _first = choice.value;
      }
      _error = null;
    });
  }

  Future<void> _pickMax() async {
    final choice = await showAppOptionsSheet<int>(
      context: context,
      title: 'Escalas no mês, no máximo',
      selected: _max,
      options: [
        for (var n = 1; n <= 10; n++)
          AppOption(value: n, label: n == 1 ? '1 escala' : '$n escalas'),
      ],
    );
    if (choice != null && mounted) setState(() => _max = choice.value);
  }

  Future<void> _save() async {
    if (_first == null || (_pair && _second == null)) {
      setState(
        () => _error = _pair
            ? 'Escolha as duas pessoas da regra.'
            : 'Escolha a pessoa da regra.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(teamRepositoryProvider).addScheduleRule(
            widget.teamId,
            kind: _kind,
            membershipId: _first!.id,
            otherMembershipId: _pair ? _second!.id : null,
            maxPerMonth: _pair ? null : _max,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final members = ref.watch(membersProvider(widget.teamId)).valueOrNull;
    final people = [
      for (final m in members ?? const <Member>[])
        if (!m.isGuest) m,
    ]..sort((a, b) => a.displayName.compareTo(b.displayName));

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Nova regra', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.lg),
            AppChoiceBar<ScheduleRuleKind>(
              options: const [
                AppChoice(value: ScheduleRuleKind.apart, label: 'Separados'),
                AppChoice(value: ScheduleRuleKind.together, label: 'Juntos'),
                AppChoice(
                  value: ScheduleRuleKind.maxPerMonth,
                  label: 'Limite no mês',
                ),
              ],
              value: _kind,
              onChanged: (kind) => setState(() {
                _kind = kind;
                _error = null;
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              switch (_kind) {
                ScheduleRuleKind.apart =>
                  'Os dois nunca ficam na mesma escala.',
                ScheduleRuleKind.together =>
                  'Quando um entra, o outro também — ou nenhum dos dois.',
                ScheduleRuleKind.maxPerMonth =>
                  'A pessoa serve no máximo este número de escalas no mês.',
              },
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppPickerField(
              label: 'Quem',
              value: _first?.displayName,
              placeholder: 'Escolher pessoa',
              icon: Icons.person_outline_rounded,
              enabled: members != null,
              onTap: () => _pick(people, second: false),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_pair)
              AppPickerField(
                label: 'Com quem',
                value: _second?.displayName,
                placeholder: 'Escolher pessoa',
                icon: Icons.person_outline_rounded,
                enabled: members != null,
                onTap: () => _pick(people, second: true),
              )
            else
              AppPickerField(
                label: 'No máximo',
                value: _max == 1 ? '1 escala no mês' : '$_max escalas no mês',
                icon: Icons.event_repeat_rounded,
                onTap: _pickMax,
              ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppNotice(
                tone: AppTone.danger,
                message: _error!,
                liveRegion: true,
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppSubmitButton(
              label: 'Salvar regra',
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
