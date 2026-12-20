import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/theme/app_icons.dart';
import 'package:louvor_app/core/storage/read_cache.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/songs/data/song_repository.dart';
import 'package:louvor_app/features/songs/domain/song_models.dart';
import 'package:louvor_app/features/songs/presentation/lyrics_reader.dart';
import 'package:louvor_app/features/songs/presentation/reader_capo.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _mount(
  WidgetTester tester,
  Widget screen, {
  required SharedPreferences prefs,
  List<Override> overrides = const [],
  Size size = const Size(400, 800),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...overrides,
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('pedal e teclado', () {
    testWidgets('PageDown, setas e espaço rolam ~80% da área visível', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final longLyrics =
          List.generate(120, (i) => 'Linha $i da letra').join('\n');

      await _mount(
        tester,
        SongLyricsScreen(
          song: Song(id: 's1', title: 'Longa', lyrics: longLyrics),
        ),
        prefs: prefs,
      );

      ScrollPosition position() =>
          tester.state<ScrollableState>(find.byType(Scrollable).first).position;

      final expectedStep = position().viewportDimension * 0.8;
      expect(position().pixels, 0);

      // PageDown rola ~80% animado (~250 ms).
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(position().pixels, closeTo(expectedStep, 1.0));

      // Seta para baixo rola mais ~80%.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(position().pixels, closeTo(expectedStep * 2, 1.0));

      // Espaço também rola para baixo ~80%.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(position().pixels, closeTo(expectedStep * 3, 1.0));

      // PageUp rola para cima ~80%.
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pumpAndSettle();
      expect(position().pixels, closeTo(expectedStep * 2, 1.0));

      // Seta para cima rola para cima ~80%.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(position().pixels, closeTo(expectedStep, 1.0));
    });

    testWidgets(
      'EventLyricsScreen: setas esquerda/direita trocam música e PageDown no fim avança',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final songs = [
          const EventSong(
            songId: '1',
            serviceId: 'culto',
            title: 'Primeira música',
          ),
          const EventSong(
            songId: '2',
            serviceId: 'culto',
            title: 'Segunda música',
          ),
          const EventSong(
            songId: '3',
            serviceId: 'culto',
            title: 'Terceira música',
          ),
        ];

        await _mount(
          tester,
          EventLyricsScreen(
            teamId: 'equipe',
            songs: songs,
            initialIndex: 0,
          ),
          prefs: prefs,
          overrides: [
            songProvider.overrideWith((ref, args) async {
              final lyrics = args.songId == '1'
                  ? List.generate(35, (i) => 'Estrofe $i').join('\n')
                  : 'Curta ${args.songId}';
              return CachedValue(
                fromCache: false,
                data: Song(
                  id: args.songId,
                  title: 'Música ${args.songId}',
                  lyrics: lyrics,
                ),
              );
            }),
          ],
        );

        ScrollPosition position() => tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position;

        expect(find.text('1 de 3'), findsOneWidget);
        expect(position().maxScrollExtent, greaterThan(0));

        // Seta esquerda na primeira música não quebra nem sai dela.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(find.text('1 de 3'), findsOneWidget);

        // PageDown rola até o fim sem trocar ainda.
        for (var i = 0;
            i < 6 && position().pixels < position().maxScrollExtent;
            i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
          await tester.pumpAndSettle();
        }
        expect(find.bySemanticsLabel('Próxima: Segunda música'), findsOneWidget);
        expect(position().pixels, closeTo(position().maxScrollExtent, 1.0));

        // Seta para baixo no fim não pula de música.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Próxima: Segunda música'), findsOneWidget);

        // PageDown já no fim passa para a próxima música.
        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pumpAndSettle();
        expect(find.text('2 de 3'), findsOneWidget);

        // Seta direita vai para a terceira; seta esquerda volta para a segunda.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(find.text('3 de 3'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(find.text('2 de 3'), findsOneWidget);
      },
    );

    testWidgets('não intercepta teclas quando um TextField está focado', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final longLyrics = List.generate(120, (i) => 'Linha $i').join('\n');

      await _mount(
        tester,
        Scaffold(
          body: Column(
            children: [
              TextField(controller: controller),
              Expanded(
                child: SongLyricsScreen(
                  song: Song(id: 's1', title: 'Longa', lyrics: longLyrics),
                ),
              ),
            ],
          ),
        ),
        prefs: prefs,
      );

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();

      final position =
          tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      expect(position.pixels, 0);
    });
  });

  group('capotraste', () {
    testWidgets(
      'transpõe cifras para baixo, mostra "Capo N / soa X" e persiste por música',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        const song = Song(
          id: 'song-b',
          title: 'Santo',
          chordsKey: 'B',
          defaultKey: 'B',
          chords: '[B]Santo [E]é o [F#]Senhor',
        );

        await _mount(
          tester,
          const SongLyricsScreen(song: song, chordMode: true),
          prefs: prefs,
          size: const Size(320, 720),
          textScale: 1.3,
        );

        expect(find.text('B'), findsWidgets);
        expect(find.text('F#'), findsOneWidget);

        // Tom › Capotraste abre a folha; escolhe a 4ª casa (soa B -> formas
        // de G, C, D).
        await tester.tap(find.byIcon(AppIcons.arrowsDownUp));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Capotraste'));
        await tester.pumpAndSettle();
        expect(find.text('Sem capo'), findsOneWidget);
        expect(find.text('1ª casa'), findsOneWidget);
        expect(find.text('7ª casa'), findsOneWidget);
        expect(find.text('Formas de G'), findsOneWidget);

        await tester.tap(find.text('4ª casa'));
        await tester.pumpAndSettle();
        expect(
          find.text('Capotraste na 4ª casa · soa B'),
          findsOneWidget,
        );
        // Fechado o painel, a grade de tons sai e a barra diz o capo.
        await tester.tap(find.byTooltip('Fechar o tom'));
        await tester.pumpAndSettle();

        expect(find.text('Capo 4 · soa B'), findsOneWidget);
        expect(find.text('G'), findsOneWidget);
        expect(find.text('C'), findsOneWidget);
        expect(find.text('D'), findsOneWidget);
        expect(find.text('F#'), findsNothing);
        expect(prefs.getInt(SongCapoController.prefKey('song-b')), 4);
        expect(tester.takeException(), isNull);

        // Subir meio tom (+): soa C, com capo 4 usa bemóis (Ab, Db, Eb).
        await tester.tap(find.byIcon(AppIcons.arrowsDownUp));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Subir meio tom'));
        await tester.tap(find.byTooltip('Fechar o tom'));
        await tester.pumpAndSettle();
        expect(find.text('Capo 4 · soa C'), findsOneWidget);
        expect(find.text('Ab'), findsOneWidget);
        expect(find.text('Db'), findsOneWidget);
        expect(find.text('Eb'), findsOneWidget);

        // Outra escala com a mesma música lembra o capo e o tom; outra música não.
        await _mount(
          tester,
          const EventLyricsScreen(
            teamId: 'equipe',
            songs: [
              EventSong(
                songId: 'song-b',
                serviceId: 'culto',
                title: 'Santo',
                key: 'B',
              ),
              EventSong(
                songId: 'song-outra',
                serviceId: 'culto',
                title: 'Outra',
                key: 'D',
              ),
            ],
            initialIndex: 0,
            chordMode: true,
          ),
          prefs: prefs,
          overrides: [
            songProvider.overrideWith((ref, args) async {
              final s = args.songId == 'song-b'
                  ? song
                  : const Song(
                      id: 'song-outra',
                      title: 'Outra',
                      chordsKey: 'D',
                      chords: '[D]Louvor [A]sempre',
                    );
              return CachedValue(fromCache: false, data: s);
            }),
          ],
        );

        // O +1 de antes também volta: a escala está no mesmo tom (B).
        expect(find.text('Capo 4 · soa C'), findsOneWidget);
        expect(find.text('Ab'), findsOneWidget);

        // Próxima música (outro songId) não herda o capo.
        await tester.tap(find.byTooltip('Próxima: Outra'));
        await tester.pumpAndSettle();
        expect(find.textContaining('soa B'), findsNothing);
        expect(find.text('D'), findsWidgets);
        expect(find.text('A'), findsOneWidget);

        // Volta para a primeira e escolhe "Sem capo" -> apaga a preferência.
        await tester.tap(find.byTooltip('Anterior: Santo'));
        await tester.pumpAndSettle();
        expect(find.text('Capo 4 · soa C'), findsOneWidget);

        await tester.tap(find.byIcon(AppIcons.arrowsDownUp));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Capotraste'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sem capo'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Fechar o tom'));
        await tester.pumpAndSettle();

        expect(find.textContaining('soa '), findsNothing);
        expect(find.text('Tom C'), findsOneWidget);
        expect(find.text('G'), findsOneWidget);
        expect(
          prefs.containsKey(SongCapoController.prefKey('song-b')),
          isFalse,
        );
      },
    );
  });
}
