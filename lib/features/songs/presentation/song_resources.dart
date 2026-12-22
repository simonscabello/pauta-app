import 'package:flutter/material.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/open_link.dart';

/// Um recurso para ensaiar: cifra, letra, YouTube, Spotify.
class SongResource {
  const SongResource({
    required this.icon,
    required this.label,
    required this.status,
    this.onTap,
  });

  final IconData icon;
  final String label;

  /// O que o toque faz ("Abrir cifra"), ou "Sem link".
  final String status;

  /// Nulo quando não há o que abrir.
  final VoidCallback? onTap;
}

/// Os ícones dos recursos, os mesmos em toda tela: a linha do repertório, a
/// folha da música na escala, a sugestão e a tela da música.
abstract final class SongResourceIcons {
  static const chords = AppIcons.musicNote;
  static const lyrics = AppIcons.article;
  static const youtube = AppIcons.playCircle;
  static const spotify = AppIcons.headphones;
}

bool _filled(String? value) => value != null && value.trim().isNotEmpty;


/// Os quatro recursos de uma música, **sempre os quatro e na mesma ordem**.
///
/// Esconder o que falta faria a grade mudar de forma de uma música para outra,
/// e "esta música está sem cifra" é justamente o que a equipe precisa ver para
/// ir atrás dela. [onOpenLyrics] abre a letra guardada; sem ele, vale o link.
List<SongResource> songResources(
  BuildContext context, {
  required String? chordsUrl,
  required String? lyricsUrl,
  required String? youtubeUrl,
  required String? spotifyUrl,
  VoidCallback? onOpenLyrics,
  VoidCallback? onOpenChords,
}) {
  SongResource link(IconData icon, String label, String? url, String action) =>
      SongResource(
        icon: icon,
        label: label,
        status: _filled(url) ? action : 'Sem link',
        onTap: _filled(url) ? () => openExternalLink(context, url!) : null,
      );

  return [
    onOpenChords != null
        ? SongResource(
            icon: SongResourceIcons.chords,
            label: 'Cifra',
            status: 'Ler no Pauta',
            onTap: onOpenChords,
          )
        : link(SongResourceIcons.chords, 'Cifra', chordsUrl, 'Abrir cifra'),
    onOpenLyrics != null
        ? SongResource(
            icon: SongResourceIcons.lyrics,
            label: 'Letra',
            status: 'Ler no app',
            onTap: onOpenLyrics,
          )
        : link(SongResourceIcons.lyrics, 'Letra', lyricsUrl, 'Abrir no site'),
    link(SongResourceIcons.youtube, 'YouTube', youtubeUrl, 'Ver no YouTube'),
    link(SongResourceIcons.spotify, 'Spotify', spotifyUrl, 'Ouvir no Spotify'),
  ];
}

/// Os recursos em grade de duas colunas: o ícone e o nome, e nada mais. O
/// "Abrir cifra", "Ver no YouTube" embaixo de cada um saiu em 12/2026: o nome
/// e a seta já dizem que abre, e o que falta fica apagado. O que o toque faz
/// continua para o leitor de tela.
///
/// É a versão da tela da música, onde há espaço.
class SongResourceGrid extends StatelessWidget {
  const SongResourceGrid({super.key, required this.resources});

  final List<SongResource> resources;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var row = 0; row < resources.length; row += 2) ...[
          if (row > 0) const SizedBox(height: AppSpacing.sm),
          // Altura igual nas duas colunas: com a fonte do sistema aumentada,
          // um rótulo quebra e o vizinho ficaria mais baixo.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _GridTile(resource: resources[row])),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: row + 1 < resources.length
                      ? _GridTile(resource: resources[row + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _GridTile extends StatelessWidget {
  const _GridTile({required this.resource});

  final SongResource resource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final available = resource.onTap != null;
    final muted = scheme.onSurfaceVariant;

    return Semantics(
      container: true,
      button: available,
      label: '${resource.label}: ${resource.status}',
      excludeSemantics: true,
      child: AppCard(
        onTap: resource.onTap,
        surface: available ? CardSurface.raised : CardSurface.plain,
        // Sem nada para abrir, o ladrilho é uma vaga: só o fio, sem
        // preenchimento e sem seta. Lê-se como lugar vazio, não como botão
        // que não responde (nem como escolhido, que é o que o azul diria).
        color: available ? null : Colors.transparent,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Icon(
              resource.icon,
              size: 22,
              color: available ? scheme.primary : muted,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              // Uma palavra só: com a fonte aumentada encolhe até caber, em
              // vez de partir no meio.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  resource.label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: available ? scheme.onSurface : muted,
                  ),
                ),
              ),
            ),
            if (available)
              Icon(
                AppIcons.caretRight,
                size: 18,
                color: muted.withValues(alpha: 0.7),
              ),
          ],
        ),
      ),
    );
  }
}

/// Os recursos numa linha só: a versão compacta, para folhas e cabeçalhos onde
/// a grade gastaria meia tela.
///
/// Mesmos ícones, mesma ordem e o mesmo estado apagado da grade — muda só a
/// arrumação. O que o toque faz vai para o leitor de tela, que não vê o ícone.
class SongResourceRow extends StatelessWidget {
  const SongResourceRow({super.key, required this.resources});

  final List<SongResource> resources;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < resources.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            Expanded(child: _RowTile(resource: resources[i])),
          ],
        ],
      ),
    );
  }
}

class _RowTile extends StatelessWidget {
  const _RowTile({required this.resource});

  final SongResource resource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final available = resource.onTap != null;
    final muted = scheme.onSurfaceVariant;

    return Semantics(
      button: available,
      label: '${resource.label}: ${resource.status}',
      excludeSemantics: true,
      child: AppCard(
        onTap: resource.onTap,
        surface: available ? CardSurface.raised : CardSurface.plain,
        // A vaga, como na grade: só o fio. Azul cheio diria "escolhido".
        color: available ? null : Colors.transparent,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.md,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              resource.icon,
              size: 22,
              color: available ? scheme.primary : muted,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              resource.label,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                color: available ? scheme.onSurface : muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (!available)
              Text(
                'Sem link',
                maxLines: 1,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
