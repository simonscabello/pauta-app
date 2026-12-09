import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_status_colors.dart';
import 'app_feedback.dart';

/// Copia e diz que copiou. Devolve `false` quando a área de transferência
/// recusou — no navegador isso acontece fora de contexto seguro —, e aí o
/// aviso manda selecionar à mão.
Future<bool> copyWithFeedback(
  BuildContext context,
  String text, {
  required String message,
}) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
  } catch (_) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Não foi possível copiar. Selecione o texto e copie à mão.',
        tone: AppTone.danger,
      );
    }
    return false;
  }
  if (context.mounted) {
    showAppSnackBar(context, message, tone: AppTone.success);
  }
  return true;
}
