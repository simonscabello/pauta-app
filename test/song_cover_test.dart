import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/theme/app_icons.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/songs/data/song_repository.dart';
import 'package:louvor_app/features/songs/domain/song_models.dart';
import 'package:louvor_app/features/songs/presentation/songs_screen.dart';
import 'package:louvor_app/shared/widgets/song_cover.dart';

void main() {
  group('SongCover.videoId', () {
    const validId = 'dQw4w9WgXcQ';
    const altId = 'AbC_12-xyZ9';

    test('extrai o id de todos os formatos aceitos do YouTube', () {
      final urls = [
        'https://youtu.be/$validId',
        'https://youtu.be/$validId?si=abc123&t=42',
        'https://www.youtube.com/watch?v=$validId',
        'https://www.youtube.com/watch?list=PL123&v=$altId&t=90s',
        'https://m.youtube.com/watch?v=$validId',
        'https://music.youtube.com/watch?v=$validId&feature=share',
        'https://www.youtube.com/embed/$validId?rel=0',
        'https://www.youtube.com/shorts/$validId',
        'https://www.youtube.com/live/$validId?si=xyz',
        'https://youtube-nocookie.com/embed/$validId',
        'youtu.be/$validId',
      ];

      expect(SongCover.videoId(urls[0]), validId);
      expect(SongCover.videoId(urls[1]), validId);
      expect(SongCover.videoId(urls[2]), validId);
      expect(SongCover.videoId(urls[3]), altId);
      for (final url in urls.skip(4)) {
        expect(SongCover.videoId(url), validId, reason: url);
      }
    });

    test('monta a miniatura mqdefault quando o id é válido', () {
      expect(
        SongCover.thumbnailUrl('https://youtu.be/$validId'),
        'https://i.ytimg.com/vi/$validId/mqdefault.jpg',
      );
      expect(SongCover.thumbnailUrl(null), isNull);
      expect(SongCover.thumbnailUrl('https://open.spotify.com/track/123'), isNull);
    });

    test('rejeita links vazios, de outros sites ou com id inválido', () {
      const invalid = [
        null,
        '',
        '   ',
        'https://open.spotify.com/track/4cOdK2wGLETKBW3PvgPWqT',
        'https://www.cifraclub.com.br/artista/musica/',
        'https://evil-youtube.com/watch?v=$validId',
        'https://notyoutu.be/$validId',
        'https://www.youtube.com/playlist?list=PL12345678901',
        'https://www.youtube.com/@canal',
        'javascript:alert(1)',
        'https://youtu.be/curto123',
        'https://youtu.be/muitoLongo123',
        'https://youtu.be/abc\$def!ghi',
      ];

      for (final url in invalid) {
        expect(SongCover.videoId(url), isNull, reason: '$url');
      }
    });
  });

  group('SongCover widget', () {
    testWidgets('sem link ou link fora do YouTube desenha nota sem rede',
        (tester) async {
      for (final url in [null, '', 'https://open.spotify.com/track/abc']) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Center(
                child: SongCover(youtubeUrl: url, size: 44),
              ),
            ),
          ),
        );

        expect(find.byIcon(AppIcons.musicNotes), findsOneWidget);
        // Sem id válido, nenhum Image entra na árvore (zero requisição).
        expect(find.byType(Image), findsNothing);
        expect(tester.getSize(find.byType(SongCover)), const Size(44, 44));
      }
    });

    testWidgets(
      'com link válido configura cacheWidth e cai no quadro de reserva em falha',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(
              body: Center(
                child: SongCover(
                  youtubeUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
                  size: 64,
                ),
              ),
            ),
          ),
        );

        final image = tester.widget<Image>(find.byType(Image));
        expect(image.excludeFromSemantics, isTrue);
        expect(image.image, isA<ResizeImage>());
        final resized = image.image as ResizeImage;
        expect(resized.width, isNotNull);
        expect(resized.width, lessThanOrEqualTo(320));
        expect(
          (resized.imageProvider as NetworkImage).url,
          'https://i.ytimg.com/vi/dQw4w9WgXcQ/mqdefault.jpg',
        );

        // O HttpClient de teste devolve 400 sem ir à rede: o quadro de reserva
        // precisa continuar no lugar com o mesmo tamanho.
        await tester.pump();
        expect(find.byIcon(AppIcons.musicNotes), findsOneWidget);
        expect(tester.getSize(find.byType(SongCover)), const Size(64, 64));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('mantém tamanho fixo com fonte aumentada e semântica silenciada',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.6),
            ),
            child: child!,
          ),
          home: const Scaffold(
            body: Center(
              child: SongCover(youtubeUrl: null, size: 44),
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(SongCover)), const Size(44, 44));
      final node = tester.getSemantics(find.byType(SongCover));
      expect(node.label, isEmpty);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  });

  testWidgets('repertório: a coluna de capas só existe se alguma tem vídeo',
      (tester) async {
    Future<void> abrir(String? video) async {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(video),
          overrides: [
            songCatalogProvider.overrideWith(
              (ref, query) async => [
                Song.fromJson({'id': '1', 'title': 'A', 'youtubeUrl': video}),
                Song.fromJson(const {'id': '2', 'title': 'B'}),
              ],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const SongsScreen(teamId: 't1'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('B'), findsWidgets);
    }

    await abrir(null);
    expect(find.byType(SongCover), findsNothing);
    await abrir('https://youtu.be/dQw4w9WgXcQ');
    expect(find.byType(SongCover), findsNWidgets(2));
  });
}
