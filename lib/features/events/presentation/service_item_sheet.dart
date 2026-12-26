import 'package:flutter/material.dart';

import '../../../core/responsive/adaptive_dialog.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_labeled_field.dart';
import '../domain/event_models.dart';

/// Nomes prontos, na ordem em que costumam acontecer. São atalho para o campo:
/// qualquer outro nome se escreve.
const _sugestoes = [
  'Oração',
  'Avisos',
  'Leitura bíblica',
  'Dízimos e ofertas',
  'Pregação',
  'Santa Ceia',
];

/// Põe ou muda um item da ordem do culto que não é música. Nulo = desistiu.
Future<EventServiceItem?> showServiceItemSheet(
  BuildContext context, {
  required String serviceId,
  EventServiceItem? item,
}) {
  return showAdaptiveSheet<EventServiceItem>(
    context: context,
    maxWidth: 520,
    builder: (_) => _ServiceItemSheet(serviceId: serviceId, item: item),
  );
}

class _ServiceItemSheet extends StatefulWidget {
  const _ServiceItemSheet({required this.serviceId, this.item});

  final String serviceId;
  final EventServiceItem? item;

  @override
  State<_ServiceItemSheet> createState() => _ServiceItemSheetState();
}

class _ServiceItemSheetState extends State<_ServiceItemSheet> {
  late final _label = TextEditingController(text: widget.item?.label ?? '');
  late final _note = TextEditingController(text: widget.item?.note ?? '');

  @override
  void dispose() {
    _label.dispose();
    _note.dispose();
    super.dispose();
  }

  void _aplicar() {
    final note = _note.text.trim();
    Navigator.pop(
      context,
      EventServiceItem(
        serviceId: widget.serviceId,
        label: _label.text.trim(),
        note: note.isEmpty ? null : note,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ListenableBuilder(
          listenable: _label,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ordem do culto', style: theme.textTheme.titleLarge),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final nome in _sugestoes)
                            ChoiceChip(
                              label: Text(nome),
                              selected: _label.text.trim() == nome,
                              onSelected: (marcado) =>
                                  _label.text = marcado ? nome : '',
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppLabeledField(
                        label: 'Nome',
                        child: TextField(
                          controller: _label,
                          textCapitalization: TextCapitalization.sentences,
                          maxLength: 60,
                          decoration: const InputDecoration(
                            hintText: 'Ex.: Testemunho',
                            counterText: '',
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppLabeledField(
                        label: 'Detalhe (opcional)',
                        child: TextField(
                          controller: _note,
                          textCapitalization: TextCapitalization.sentences,
                          maxLength: 280,
                          decoration: const InputDecoration(
                            hintText: 'Ex.: Pr. João, Salmo 23',
                            counterText: '',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              // Fora da rolagem: com o teclado aberto, o botão não some.
              OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: AppSpacing.sm,
                overflowSpacing: AppSpacing.sm,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: _label.text.trim().isEmpty ? null : _aplicar,
                    child: Text(widget.item == null ? 'Adicionar' : 'Aplicar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
