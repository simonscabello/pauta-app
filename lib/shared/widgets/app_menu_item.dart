import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';

/// Uma opção de menu ⋮ com o ícone na frente: o ícone se reconhece antes do
/// texto, e o menu de ações deixa de ser uma lista de frases (12/2026).
///
/// [destructive] pinta ícone e texto de vermelho (excluir, remover,
/// desconectar): é o que não se desfaz e não pode ter o mesmo peso das outras.
PopupMenuItem<T> appMenuItem<T>({
  required T value,
  required IconData icon,
  required String label,
  bool destructive = false,
  bool enabled = true,
}) {
  return PopupMenuItem<T>(
    value: value,
    enabled: enabled,
    child: _MenuItemLabel(icon: icon, label: label, destructive: destructive),
  );
}

class _MenuItemLabel extends StatelessWidget {
  const _MenuItemLabel({
    required this.icon,
    required this.label,
    required this.destructive,
  });

  final IconData icon;
  final String label;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = destructive ? scheme.error : null;
    return Row(
      children: [
        Icon(icon, size: 20, color: color ?? scheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Text(label, style: color == null ? null : TextStyle(color: color)),
        ),
      ],
    );
  }
}
