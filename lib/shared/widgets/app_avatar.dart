import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import 'brand_avatar.dart';

class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.radius = 20,
  });

  final String name;

  /// Caminho devolvido pela API ("/uploads/avatars/x.jpg"). Absoluto tambem
  /// funciona. Nulo, vazio ou com falha de carregamento cai no desenho da
  /// pessoa ([BrandAvatar]): a lista de integrantes não pode ficar com buracos
  /// quando a rede oscila.
  final String? imageUrl;
  final double radius;

  String? get _absoluteUrl {
    final url = imageUrl;
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('http')) return url;
    return '${AppConfig.apiBaseUrl}$url';
  }

  @override
  Widget build(BuildContext context) {
    final url = _absoluteUrl;
    final drawing = BrandAvatar(name: name, size: radius * 2);

    // O avatar é decoração: o nome vem sempre escrito ao lado.
    return ExcludeSemantics(
      child: url == null
          ? drawing
          : ClipOval(
              child: Image.network(
                url,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                // O desenho fica visível enquanto a foto carrega, em vez de um
                // círculo vazio piscando na lista.
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : drawing,
                errorBuilder: (_, __, ___) => drawing,
              ),
            ),
    );
  }
}
