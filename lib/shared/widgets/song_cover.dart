import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_spacing.dart';

/// Capa quadrada de uma música, tirada da miniatura do YouTube.
///
/// Sem link do YouTube, sem rede ou em caso de falha, desenha um quadrado do
/// mesmo tamanho com a nota do tema — a linha nunca muda de altura nem exibe
/// ícone de imagem quebrada.
class SongCover extends StatelessWidget {
  const SongCover({
    super.key,
    required this.youtubeUrl,
    this.size = 44,
    this.borderRadius,
  });

  final String? youtubeUrl;
  final double size;
  final double? borderRadius;

  static final RegExp _validId = RegExp(r'^[A-Za-z0-9_-]{11}$');

  static const Set<String> _shortHosts = {'youtu.be', 'www.youtu.be'};

  static const Set<String> _youtubeHosts = {
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'music.youtube.com',
    'youtube-nocookie.com',
    'www.youtube-nocookie.com',
  };

  /// Extrai e valida o identificador de 11 caracteres de um link do YouTube.
  ///
  /// Nulo para links vazios, de outros sites, playlists ou canais — evita
  /// qualquer requisição de rede quando não há vídeo identificável.
  static String? videoId(String? url) {
    final trimmed = url?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;

    var uri = Uri.tryParse(trimmed);
    if (uri == null) return null;

    // Aceita links colados sem esquema ("youtu.be/ID"), sem abrir porta para
    // esquemas estranhos como `javascript:` ou `data:`.
    if (!uri.hasScheme) {
      if (trimmed.contains(' ')) return null;
      uri = Uri.tryParse('https://$trimmed');
      if (uri == null) return null;
    } else if (uri.scheme != 'http' && uri.scheme != 'https') {
      return null;
    }

    final host = uri.host.toLowerCase();
    final segments = [
      for (final segment in uri.pathSegments)
        if (segment.isNotEmpty) segment,
    ];

    String? candidate;
    if (_shortHosts.contains(host)) {
      if (segments.isNotEmpty) candidate = segments.first;
    } else if (_youtubeHosts.contains(host)) {
      if (segments.isEmpty || segments.first == 'watch') {
        candidate = uri.queryParameters['v'];
      } else if (segments.length >= 2 &&
          const {'embed', 'shorts', 'live', 'v'}.contains(segments.first)) {
        candidate = segments[1];
      }
    }

    if (candidate == null || !_validId.hasMatch(candidate)) return null;
    return candidate;
  }

  /// Endereço da miniatura 16:9 (`mqdefault`, sem barras pretas) para o link.
  static String? thumbnailUrl(String? youtubeUrl) {
    final id = videoId(youtubeUrl);
    return id == null ? null : 'https://i.ytimg.com/vi/$id/mqdefault.jpg';
  }

  double get _radius {
    if (borderRadius != null) return borderRadius!;
    if (size >= 52) return AppSpacing.radiusMd;
    if (size <= 32) return AppSpacing.radiusXs;
    return AppSpacing.radiusSm;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(_radius);
    final url = thumbnailUrl(youtubeUrl);

    final placeholder = ColoredBox(
      color: AppColors.disabledFill(scheme),
      child: Center(
        child: Icon(
          AppIcons.musicNotes,
          size: size * 0.45,
          color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
          // Mantém o ícone proporcional dentro do quadrado fixo com fonte alta.
          applyTextScaling: false,
        ),
      ),
    );

    // `mqdefault.jpg` é 320×180 (16:9): ao recortar em quadrado com `cover`, a
    // altura precisa alcançar `size * dpr`, então a largura decodificada segue
    // a proporção 16:9 sem desperdiçar memória nem borrar a miniatura.
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheWidth = (size * dpr * 16 / 9).round().clamp(1, 320);

    final content = url == null
        ? placeholder
        : Image.network(
            url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheWidth: cacheWidth,
            excludeFromSemantics: true,
            // Mantém o quadro de reserva até o primeiro frame pronto, evitando
            // piscar vazio entre o fim do download e a decodificação.
            frameBuilder: (_, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded || frame != null) return child;
              return placeholder;
            },
            errorBuilder: (_, __, ___) => placeholder,
          );

    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          // Fio discreto por cima da capa para que miniaturas de fundo claro
          // ou escuro não se misturem ao cartão.
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.65),
            ),
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: content,
          ),
        ),
      ),
    );
  }
}
