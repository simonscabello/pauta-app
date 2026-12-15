import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_choice_bar.dart';
import '../../../shared/widgets/app_detail_header.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_labeled_field.dart';
import '../../../shared/widgets/app_states.dart';
import '../../../shared/widgets/app_submit_button.dart';
import '../../../shared/widgets/form_scaffold.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/unsaved_changes_guard.dart';
import '../../../shared/widgets/app_menu_item.dart';
import '../../events/data/event_repository.dart';
import '../../events/domain/event_datetime.dart';
import '../data/event_review_repository.dart';
import '../domain/event_review.dart';

/// Avaliação da escala pela liderança: um termômetro por pergunta, um texto,
/// e um termômetro e uma nota opcionais por escalado. As avaliações dos
/// outros líderes da época aparecem embaixo, só leitura.
class EventReviewScreen extends ConsumerStatefulWidget {
  const EventReviewScreen({super.key, required this.eventId});

  final String eventId;

  @override
  ConsumerState<EventReviewScreen> createState() => _EventReviewScreenState();
}

class _EventReviewScreenState extends ConsumerState<EventReviewScreen>
    with UnsavedChangesTracker {
  final _text = TextEditingController();
  final _answers = <String, int>{};
  final _scores = <String, int?>{};
  final _notes = <String, TextEditingController>{};
  bool _populated = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    for (final c in _notes.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _noteFor(String id) =>
      _notes.putIfAbsent(id, TextEditingController.new);

  @override
  String unsavedSignature() => [
        _text.text.trim(),
        (_answers.entries.map((e) => '${e.key}=${e.value}').toList()..sort())
            .join(','),
        (_scores.entries.map((e) => '${e.key}=${e.value}').toList()..sort())
            .join(','),
        (_notes.entries.map((e) => '${e.key}=${e.value.text.trim()}').toList()
              ..sort())
            .join(','),
      ].join('|');

  void _populate(EventReview? mine) {
    _populated = true;
    if (mine == null) return;
    _answers.addAll(mine.answers);
    _text.text = mine.text ?? '';
    for (final p in mine.people) {
      _scores[p.membershipId] = p.score;
      _noteFor(p.membershipId).text = p.note ?? '';
    }
  }

  Future<void> _save(List<_Person> people) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref.read(eventReviewRepositoryProvider).save(
        widget.eventId,
        answers: _answers,
        text: _text.text.trim(),
        people: [
          for (final p in people)
            if (_scores[p.id] != null || _noteFor(p.id).text.trim().isNotEmpty)
              ReviewPerson(
                membershipId: p.id,
                name: p.name,
                score: _scores[p.id],
                note: _noteFor(p.id).text.trim(),
              ),
        ],
      );
      ref.invalidate(eventReviewsProvider(widget.eventId));
      ref.invalidate(memberReviewSummaryProvider);
      ref
        ..invalidate(pendingReviewsProvider)
        ..invalidate(pendingReviewsInMonthProvider);
      if (!mounted) return;
      markSaved();
      context.pop();
      showAppSnackBar(
        context,
        saved.others.isEmpty
            ? 'Avaliação salva.'
            : 'Avaliação salva. A liderança da época também lê.',
        tone: AppTone.success,
      );
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Apagar sua avaliação?',
      message: 'Os termômetros, o texto e as notas de cada pessoa somem. '
          'As avaliações dos outros líderes ficam.',
      confirmLabel: 'Apagar avaliação',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(eventReviewRepositoryProvider).delete(widget.eventId);
      ref.invalidate(eventReviewsProvider(widget.eventId));
      ref.invalidate(memberReviewSummaryProvider);
      ref
        ..invalidate(pendingReviewsProvider)
        ..invalidate(pendingReviewsInMonthProvider);
      if (!mounted) return;
      markSaved();
      context.pop();
      showAppSnackBar(context, 'Avaliação apagada.');
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.message, tone: AppTone.danger);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reviewsAsync = ref.watch(eventReviewsProvider(widget.eventId));
    final eventAsync = ref.watch(eventProvider(widget.eventId));
    final appBar = AppBar(title: const Text('Avaliar escala'));

    if (reviewsAsync.isLoading || eventAsync.isLoading) {
      return const Scaffold(body: AppLoading());
    }
    final error = reviewsAsync.error ?? eventAsync.error;
    if (error != null) {
      return Scaffold(
        appBar: appBar,
        body: AppErrorState(
          message: error is ApiException
              ? error.message
              : 'Não foi possível carregar a avaliação.',
          onRetry: () {
            ref.invalidate(eventReviewsProvider(widget.eventId));
            ref.invalidate(eventProvider(widget.eventId));
          },
        ),
      );
    }

    final data = reviewsAsync.requireValue;
    final event = eventAsync.requireValue.data;
    if (!data.canReview) {
      return Scaffold(
        appBar: appBar,
        body: const AppEmptyState(
          icon: AppIcons.thermometer,
          title: 'Ainda não dá para avaliar',
          message: 'A avaliação abre depois que o culto começa.',
        ),
      );
    }
    // Quem respondeu "não posso" não serviu: o servidor recusa avaliá-lo.
    // Uma pessoa em duas funções aparece uma vez, com as duas.
    final byId = <String, _Person>{};
    for (final group in event.assignments) {
      for (final m in group.members) {
        if (event.confirmations[m.membershipId] == false) continue;
        byId
            .putIfAbsent(
              m.membershipId,
              () => (
                id: m.membershipId,
                name: m.displayName,
                avatarUrl: m.avatarUrl,
                roles: <String>[],
              ),
            )
            .roles
            .add(group.positionName);
      }
    }
    final people = byId.values.toList();
    if (!_populated) _populate(data.mine);
    // Os campos de nota existem antes da foto inicial: senão, só abrir a
    // tela já contaria como alteração.
    for (final p in people) {
      _noteFor(p.id);
    }
    markUnsavedBaseline();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final timezone =
        event.timezone.isEmpty ? 'America/Sao_Paulo' : event.timezone;
    final divider = Divider(height: 1, color: scheme.outlineVariant);

    return FormScaffold(
      isDirty: hasUnsavedChanges,
      appBar: AppBar(
        title: const Text('Avaliar escala'),
        actions: [
          if (data.mine != null)
            PopupMenuButton<String>(
              tooltip: 'Mais opções',
              onSelected: (_) => _delete(),
              itemBuilder: (menuContext) => [
                appMenuItem(
                  value: 'delete',
                  icon: AppIcons.trash,
                  label: 'Apagar minha avaliação',
                  destructive: true,
                ),
              ],
            ),
        ],
      ),
      bottomAction: AppSubmitButton(
        label: 'Salvar avaliação',
        loading: _saving,
        onPressed: () => _save(people),
      ),
      children: [
        // A escala avaliada e quem lê, num cartão: nada solto no papel.
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: AppDetailHeader(
            title: formatEventWeekdayDate(event.startsAt, timezone),
            lines: [
              if (event.hasTitle)
                Text(
                  event.title!,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              Text(
                'Só quem lidera agora lê. Quem entrar na liderança depois '
                'não vê, e a equipe nunca vê.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        // A legenda vem antes das notas: depois delas, quem avalia já tinha
        // decidido o que o 1 e o 5 queriam dizer.
        const SectionHeader(
          title: 'A escala',
          subtitle: '1 = ruim · 5 = ótimo. Pode pular a pergunta.',
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final q in data.questions) ...[
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(q.text, style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.sm),
                      _Thermometer(
                        value: _answers[q.key],
                        onChanged: (v) => setState(() {
                          if (v == null) {
                            _answers.remove(q.key);
                          } else {
                            _answers[q.key] = v;
                          }
                        }),
                      ),
                    ],
                  ),
                ),
                divider,
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: AppLabeledField(
                  label: 'O que deu certo e o que melhorar (opcional)',
                  child: TextField(
                    controller: _text,
                    enabled: !_saving,
                    onChanged: (_) => setState(() {}),
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: 2000,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (people.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(
            title: 'Quem serviu',
            subtitle: 'Opcional. Os números ajudam o Copiloto de Escalas a '
                'sugerir; as notas não saem do Pauta.',
          ),
          // Um cartão por pessoa: o termômetro e a nota de cada uma ficam
          // juntos, e a próxima pessoa começa num cartão novo.
          for (final p in people)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _PersonReviewCard(
                person: p,
                score: _scores[p.id],
                onScoreChanged: (v) => setState(() => _scores[p.id] = v),
                note: _noteFor(p.id),
                enabled: !_saving,
                onNoteChanged: () => setState(() {}),
              ),
            ),
        ],
        if (_error != null) FormErrorBanner(message: _error!),
        if (data.others.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          for (final review in data.others) ...[
            _OtherReview(review: review, questions: data.questions),
            const SizedBox(height: AppSpacing.lg),
          ],
        ],
      ],
    );
  }
}

typedef _Person = ({
  String id,
  String name,
  String? avatarUrl,
  List<String> roles,
});

/// Quem serviu: a foto, o nome e as funções no topo, o termômetro e a nota
/// embaixo, tudo no mesmo cartão.
class _PersonReviewCard extends StatelessWidget {
  const _PersonReviewCard({
    required this.person,
    required this.score,
    required this.onScoreChanged,
    required this.note,
    required this.enabled,
    required this.onNoteChanged,
  });

  final _Person person;
  final int? score;
  final ValueChanged<int?> onScoreChanged;
  final TextEditingController note;
  final bool enabled;
  final VoidCallback onNoteChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppAvatar(name: person.name, imageUrl: person.avatarUrl),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(person.name, style: theme.textTheme.titleSmall),
                    Text(
                      person.roles.join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _Thermometer(value: score, onChanged: onScoreChanged),
          const SizedBox(height: AppSpacing.md),
          AppLabeledField(
            label: 'Nota (opcional)',
            child: TextField(
              controller: note,
              enabled: enabled,
              onChanged: (_) => onNoteChanged(),
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Algo sobre ${person.name} nesta escala',
              ),
              minLines: 1,
              maxLines: 4,
              maxLength: 500,
            ),
          ),
        ],
      ),
    );
  }
}

/// O termômetro de 1 a 5. Tocar de novo no escolhido limpa.
class _Thermometer extends StatelessWidget {
  const _Thermometer({required this.value, required this.onChanged});

  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppChoiceBar<int>(
      expanded: true,
      // 0 não é opção: sem resposta, nenhum segmento fica aceso.
      value: value ?? 0,
      options: [
        for (var i = 1; i <= 5; i++) AppChoice(value: i, label: '$i'),
      ],
      onChanged: (v) => onChanged(v == value ? null : v),
    );
  }
}

class _OtherReview extends StatelessWidget {
  const _OtherReview({required this.review, required this.questions});

  final EventReview review;
  final List<ReviewQuestion> questions;

  @override
  Widget build(BuildContext context) {
    return AppGroup(
      title: 'Avaliação de ${review.authorName}',
      children: [
        for (final q in questions)
          if (review.answers[q.key] != null)
            AppGroupRow(
              title: q.text,
              trailing: Text('${review.answers[q.key]}'),
              showChevron: false,
            ),
        if ((review.text ?? '').isNotEmpty)
          AppGroupRow(title: review.text!, showChevron: false),
        for (final p in review.people)
          AppGroupRow(
            title: p.score == null ? p.name : '${p.name} · ${p.score}',
            subtitle: p.note,
            showChevron: false,
          ),
      ],
    );
  }
}
