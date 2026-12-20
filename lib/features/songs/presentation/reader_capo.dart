import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/responsive/adaptive_dialog.dart';
import '../../../core/storage/shared_preferences_provider.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../domain/chord_sheet.dart';

/// A casa do capotraste escolhida neste aparelho para cada música (1 a 7, ou 0
/// sem capo). Vale para esta pessoa em qualquer escala; "Sem capo" apaga a
/// chave.
class SongCapoController extends StateNotifier<int> {
  SongCapoController(this._prefs, this._songId) : super(_read(_prefs, _songId));

  static const maxFret = 7;

  static String prefKey(String songId) => 'song_capo_$songId';

  final SharedPreferences? _prefs;
  final String _songId;

  static int _read(SharedPreferences? prefs, String songId) {
    final saved = prefs?.getInt(prefKey(songId)) ?? 0;
    return saved.clamp(0, maxFret);
  }

  Future<void> setFret(int fret) async {
    final clamped = fret.clamp(0, maxFret);
    state = clamped;
    try {
      if (clamped == 0) {
        await _prefs?.remove(prefKey(_songId));
      } else {
        await _prefs?.setInt(prefKey(_songId), clamped);
      }
    } catch (_) {
      // Preferência que não gravou vale só para esta sessão.
    }
  }
}

final songCapoProvider =
    StateNotifierProvider.family<SongCapoController, int, String>(
  (ref, songId) {
    SharedPreferences? prefs;
    try {
      prefs = ref.watch(sharedPreferencesProvider);
    } catch (_) {
      prefs = null;
    }
    return SongCapoController(prefs, songId);
  },
);

/// O tom das formas mostradas na cifra quando há capotraste.
///
/// Sem capo (`capo <= 0`), devolve [target] como veio — inclusive nulo quando o
/// tom da escala não é da lista e a pessoa ainda não mexeu no −/+, preservando
/// o aviso de cifra original. Com capo N, transpõe N semitons para baixo a
/// partir do tom que está valendo (`target ?? sourceKey`).
String? capoTargetKey({
  required String? target,
  required String? sourceKey,
  required int capo,
}) {
  if (capo <= 0) return target;
  final sounding = target ?? sourceKey;
  if (sounding == null) return target;
  return shiftMusicalKey(sounding, -capo);
}

/// Abre a folha para escolher "Sem capo" ou a casa de 1 a 7.
///
/// Devolve a casa escolhida (`0` para "Sem capo", `1` a `7`), ou nulo se a
/// folha foi fechada sem escolha.
Future<int?> showCapoSheet(
  BuildContext context, {
  required int selected,
  required String? soundingKey,
}) {
  return showAdaptiveSheet<int>(
    context: context,
    maxWidth: AppSpacing.formMaxWidth,
    builder: (_) => _CapoSheet(selected: selected, soundingKey: soundingKey),
  );
}

class _CapoSheet extends StatelessWidget {
  const _CapoSheet({required this.selected, required this.soundingKey});

  final int selected;
  final String? soundingKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                0,
                AppSpacing.xl,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Capotraste', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    soundingKey == null
                        ? 'Guardado só neste aparelho para esta música'
                        : 'Soa em $soundingKey · guardado só neste aparelho',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            for (var fret = 0; fret <= SongCapoController.maxFret; fret++)
              _CapoOptionRow(
                fret: fret,
                soundingKey: soundingKey,
                selected: fret == selected,
                onTap: () => Navigator.of(context).pop(fret),
              ),
          ],
        ),
      ),
    );
  }
}

class _CapoOptionRow extends StatelessWidget {
  const _CapoOptionRow({
    required this.fret,
    required this.soundingKey,
    required this.selected,
    required this.onTap,
  });

  final int fret;
  final String? soundingKey;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final label = fret == 0 ? 'Sem capo' : '$fretª casa';
    final shapeKey = soundingKey == null
        ? null
        : fret == 0
            ? soundingKey
            : shiftMusicalKey(soundingKey!, -fret);

    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.touchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: selected ? scheme.primary : scheme.onSurface,
                        ),
                      ),
                      if (shapeKey != null)
                        Text(
                          'Formas de $shapeKey',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: AppSpacing.md),
                  Icon(AppIcons.check, size: 20, color: scheme.primary),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// O −/+ que esta pessoa deixou na cifra de cada música, guardado neste
/// aparelho junto com o tom sobre o qual foi feito ([base]). Abrir a cifra de
/// novo volta ao mesmo tom; se o tom combinado mudou, o ajuste deixa de valer.
abstract final class SongKeySteps {
  static String prefKey(String songId) => 'song_key_steps_$songId';

  static SharedPreferences? prefsOf(WidgetRef ref) {
    try {
      return ref.read(sharedPreferencesProvider);
    } catch (_) {
      return null;
    }
  }

  static int? read(SharedPreferences? prefs, String songId, String? base) {
    final saved = prefs?.getString(prefKey(songId));
    if (saved == null) return null;
    final sep = saved.lastIndexOf('|');
    if (sep < 0 || saved.substring(0, sep) != (base ?? '')) return null;
    return int.tryParse(saved.substring(sep + 1));
  }

  static Future<void> write(
    SharedPreferences? prefs,
    String songId,
    String? base,
    int? steps,
  ) async {
    try {
      if (steps == null || steps % 12 == 0) {
        await prefs?.remove(prefKey(songId));
      } else {
        await prefs?.setString(prefKey(songId), '${base ?? ''}|$steps');
      }
    } catch (_) {
      // Preferência que não gravou vale só para esta sessão.
    }
  }
}
