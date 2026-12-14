import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';

/// O rótulo **em cima** do campo, e não dentro dele (12/2026).
///
/// Veio do login: o rótulo que flutuava dentro da borda virava letra miúda
/// no canto quando o campo tinha valor, e o formulário parecia uma pilha de
/// caixas iguais. Em cima, ele fica legível o tempo todo e cada campo vira
/// um bloco com nome. O campo dentro não leva `labelText`; o exemplo do que
/// escrever vai em `hintText`, e o ícone em `prefixIcon`.
class AppLabeledField extends StatelessWidget {
  const AppLabeledField({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        child,
      ],
    );
  }
}
