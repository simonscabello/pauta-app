import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/storage/read_cache.dart';
import 'package:louvor_app/core/theme/app_icons.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/songs/data/song_repository.dart';
import 'package:louvor_app/features/songs/domain/song_models.dart';
import 'package:louvor_app/features/songs/presentation/lyrics_reader.dart';

Future<void> _open(
  WidgetTester tester,
  Widget screen, {
  List<Override> overrides = const [],
  double scale = 1.3,
  double? letterSpacing,
}) async {
  tester.view.physicalSize = const Size(320, 720);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale))
              .applyTextStyleOverrides(
                lineHeightScaleFactorOverride: null,
                letterSpacingOverride: letterSpacing,
                wordSpacingOverride: null,
                paragraphSpacingOverride: null,
              ),
          child: child!,
        ),
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const sheet = '[Intro]\n[D] [A/C#] [Bm7(b5)]\n\n[D]Em tua [A/C#]casa '
      'cantamos juntos esta frase comprida que precisa quebrar.';

  testWidgets('320 px, fonte 1.3x, ajuste da letra e do tom da cifra',
      (tester) async {
    const song = Song(
      id: '1',
      title: 'Em tua casa',
      chordsKey: 'D',
      defaultKey: 'E',
      chords: sheet,
    );
    await _open(tester, const SongLyricsScreen(song: song, chordMode: true));

    expect(find.text('B/D#'), findsNWidgets(2));
    final fontBefore =
        tester.widget<Text>(find.text('B/D#').first).style!.fontSize!;
    await tester.tap(find.byTooltip('Mais opções da leitura'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aparência da leitura'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Aumentar a letra'));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byTooltip('Aumentar a letra'))).pop();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Aumentar a letra'), findsNothing);
    expect(
      tester.widget<Text>(find.text('B/D#').first).style!.fontSize,
      greaterThan(fontBefore),
    );
    await tester.tap(find.byIcon(AppIcons.arrowsDownUp));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Subir meio tom'));
    await tester.pumpAndSettle();
    expect(find.text('C/E'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Baixar meio tom'));
    await tester.pumpAndSettle();
    expect(find.text('B/D#'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('acorde só no fim do verso fica em cima, e não na mesma linha',
      (tester) async {
    const song = Song(
      id: '1',
      title: 'Te adorar',
      chords: '[Intro] [E]  [B]\nEm ti  [F#m]',
    );
    await _open(tester, const SongLyricsScreen(song: song, chordMode: true));

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('E'), closeTo(top('Intro'), 3));
    expect(top('F#m'), lessThan(top('ti  ')));
  });

  testWidgets('acordes juntos não partem a palavra', (tester) async {
    const song = Song(
      id: '1',
      title: 'Sou Feliz',
      chords: 'Se paz a mais doce me d[D/F#]e[E/G#]res gozar',
    );
    await _open(tester, const SongLyricsScreen(song: song, chordMode: true));

    // A palavra inteira num texto só, e os dois acordes em cima dela, um
    // depois do outro, mesmo que o segundo passe do fim da palavra.
    expect(find.text('deres '), findsOneWidget);
    final word = tester.getRect(find.text('deres '));
    final first = tester.getRect(find.text('D/F#'));
    final second = tester.getRect(find.text('E/G#'));
    expect(first.bottom, lessThanOrEqualTo(word.top + 1));
    expect(first.left, greaterThan(word.left));
    expect(second.left, greaterThanOrEqualTo(first.right));
    expect(second.top, closeTo(first.top, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('acorde largo não abre buraco na frase', (tester) async {
    const song = Song(
      id: '1',
      title: 'Castelo Forte',
      chords: '[Dm7]E a fé\n[Dm7]E [G]ti',
    );
    await _open(tester, const SongLyricsScreen(song: song, chordMode: true));

    // Sem acorde na palavra seguinte, o acorde passa por cima dela: a letra
    // continua junta.
    final semAcorde = tester.getRect(find.text('E ').first);
    expect(
      tester.getRect(find.text('Dm7').first).right,
      greaterThan(semAcorde.right),
    );
    expect(
      tester.getRect(find.text('a ')).left,
      closeTo(semAcorde.right, 0.5),
    );

    // Com acorde, a palavra anda até os dois não se encostarem.
    final segundo = tester.getRect(find.text('Dm7').last);
    final g = tester.getRect(find.text('G'));
    expect(g.left, greaterThan(segundo.right));
    expect(tester.getRect(find.text('ti')).left, closeTo(g.left, 0.5));
    expect(tester.takeException(), isNull);
  });

  // A palavra cabe inteira no espaço que a medida reservou para ela.
  void expectWhole(WidgetTester tester, String word) {
    final p = tester.renderObject<RenderParagraph>(find.text(word));
    expect(
      p.size.width,
      greaterThanOrEqualTo(p.getMaxIntrinsicWidth(double.infinity) - 0.01),
    );
  }

  // Na fonte dos testes o negrito não muda a largura; o espaçamento sim, e
  // os dois passam pelo mesmo caminho da medida.
  testWidgets('espaçamento do sistema não corta a palavra', (tester) async {
    const song = Song(
      id: '1',
      title: 'Sou Feliz',
      chords: 'Se paz a mais doce me deres [A]gozar',
    );
    await _open(
      tester,
      const SongLyricsScreen(song: song, chordMode: true),
      letterSpacing: 4,
    );
    expectWhole(tester, 'gozar');
    expect(tester.takeException(), isNull);
  });

  testWidgets('palavra mais larga que a tela encolhe até caber',
      (tester) async {
    const word = 'Hosaaaaaaaaaaaaaaaaaaaaaana';
    const song = Song(id: '1', title: 'Hosana', chords: '[D]$word');
    await _open(
      tester,
      const SongLyricsScreen(song: song, chordMode: true),
      scale: 3,
    );
    expectWhole(tester, word);
    expect(tester.getRect(find.text(word)).right, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('acordes em graus pela folha de aparência', (tester) async {
    const song = Song(
      id: '1',
      title: 'Em tua casa',
      chordsKey: 'D',
      defaultKey: 'E',
      chords: sheet,
    );
    await _open(tester, const SongLyricsScreen(song: song, chordMode: true));

    await tester.tap(find.byTooltip('Mais opções da leitura'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aparência da leitura'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Acordes em graus'));
    await tester.tap(find.text('Acordes em graus'));
    await tester.pumpAndSettle();
    expect(find.text('V/VII'), findsWidgets);
    expect(find.text('B/D#'), findsNothing);
  });

  testWidgets('destino anotado permite ajustar a partir do tom escrito',
      (tester) async {
    const song = Song(
      id: '1',
      title: 'Em tua casa',
      chordsKey: 'D',
      defaultKey: 'G (capo 2)',
      chords: sheet,
    );
    await _open(tester, const SongLyricsScreen(song: song, chordMode: true));
    expect(find.text('A cifra está como foi escrita, em D.'), findsOneWidget);
    expect(find.text('A/C#'), findsNWidgets(2));
    await tester.tap(find.byIcon(AppIcons.arrowsDownUp));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Baixar meio tom'));
    await tester.pumpAndSettle();
    expect(find.text('Ab/C'), findsNWidgets(2));
    expect(find.textContaining('como foi escrita'), findsNothing);
  });

  testWidgets('sem o tom escrito, mantém a cifra original e avisa',
      (tester) async {
    const song =
        Song(id: '1', title: 'Em tua casa', chords: sheet, defaultKey: 'E');
    await _open(tester, const SongLyricsScreen(song: song, chordMode: true));
    expect(
      find.text('O tom em que a cifra foi escrita não foi informado.'),
      findsOneWidget,
    );
    expect(find.text('A/C#'), findsNWidgets(2));
    // Sem o tom escrito não há o que transpor: a barra fica sem o Tom.
    expect(find.byIcon(AppIcons.arrowsDownUp), findsNothing);
  });

  testWidgets(
      'Próxima usa o tom de cada música e oferece o site quando falta cifra',
      (tester) async {
    final teams = <String>[];
    const songs = [
      EventSong(songId: '1', serviceId: 'culto', title: 'Primeira', key: 'F'),
      EventSong(songId: '2', serviceId: 'culto', title: 'Segunda', key: 'Bb'),
      EventSong(
        songId: '3',
        serviceId: 'culto',
        title: 'Terceira',
        chordsUrl: 'https://example.org/terceira',
      ),
    ];
    await _open(
      tester,
      const EventLyricsScreen(
        teamId: 'equipe',
        songs: songs,
        initialIndex: 0,
        chordMode: true,
      ),
      overrides: [
        songProvider.overrideWith((ref, args) async {
          teams.add(args.teamId);
          return CachedValue(
            fromCache: false,
            data: Song(
              id: args.songId,
              title: 'Ensaio',
              defaultKey: 'C',
              chordsKey: 'D',
              chords: args.songId == '3' ? null : '[A/C#]Canto',
            ),
          );
        }),
      ],
    );
    expect(find.text('C/E'), findsOneWidget);
    await tester.tap(find.byIcon(AppIcons.arrowsDownUp));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Baixar meio tom'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Próxima: Segunda'));
    await tester.pumpAndSettle();
    expect(find.text('2 de 3'), findsOneWidget);
    expect(find.text('F/A'), findsOneWidget);
    // O painel do tom segue aberto, já no tom desta música.
    expect(find.byTooltip('Subir meio tom'), findsOneWidget);
    await tester.tap(find.byTooltip('Próxima: Terceira'));
    await tester.pumpAndSettle();
    expect(
      find.text('A cifra desta música ainda não foi guardada no Pauta.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextButton, 'Abrir no site'), findsOneWidget);
    // Sem cifra para transpor, o painel do tom dá lugar à barra.
    expect(find.byTooltip('Subir meio tom'), findsNothing);
    expect(find.text('Rolagem'), findsOneWidget);
    expect(teams, ['equipe', 'equipe', 'equipe']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('arrastar para o lado troca de música; rolar e a pinça, não',
      (tester) async {
    await _open(
      tester,
      const EventLyricsScreen(
        teamId: 'equipe',
        eventId: 'escala',
        songs: [
          EventSong(songId: '1', serviceId: 'culto', title: 'Primeira'),
          EventSong(songId: '2', serviceId: 'culto', title: 'Segunda'),
        ],
        initialIndex: 0,
      ),
      overrides: [
        songProvider.overrideWith(
          (ref, args) async => CachedValue(
            fromCache: false,
            data: Song(
              id: args.songId,
              title: args.songId == '1' ? 'Primeira' : 'Segunda',
              // A letra é SelectableText: o arrasto começa em cima dela.
              lyrics: List.filled(30, 'Canto ${args.songId}').join('\n'),
            ),
          ),
        ),
      ],
    );
    // "Marcar como tocada" saiu em 12/2026.
    expect(find.text('Marcar como tocada'), findsNothing);
    final center = tester.getCenter(find.byType(AutoScrollList));

    await tester.dragFrom(center, const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(find.text('Segunda'), findsOneWidget);

    await tester.dragFrom(center, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(find.text('Primeira'), findsOneWidget);

    // Na primeira, para trás não há nada.
    await tester.dragFrom(center, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(find.text('Primeira'), findsOneWidget);

    // Rolar com o dedo meio torto continua sendo rolar.
    await tester.dragFrom(center, const Offset(40, -200));
    await tester.pumpAndSettle();
    expect(find.text('Segunda'), findsNothing);

    // A pinça que anda para o lado muda a letra, não a música.
    final a = await tester.startGesture(center - const Offset(20, 0));
    final b =
        await tester.startGesture(center + const Offset(20, 0), pointer: 9);
    for (var i = 0; i < 10; i++) {
      await a.moveBy(const Offset(-20, 0));
      await b.moveBy(const Offset(-5, 0));
      await tester.pump();
    }
    // O que andou mais sai por último: sozinho, seria um arrasto para o lado.
    await b.up();
    await a.up();
    await tester.pumpAndSettle();
    expect(find.text('Segunda'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('versões da cifra', () {
    const song = Song(
      id: '1',
      title: 'Digno',
      chordsKey: 'D',
      chords: '[D]Digno',
      chordVersions: [
        ChordVersion(
          id: 'v1',
          name: 'Correção',
          chords: '[Em]Digno',
          createdByName: 'Samuel',
        ),
      ],
    );

    testWidgets('no repertório abre na original e troca pela folha',
        (tester) async {
      await _open(tester, const SongLyricsScreen(song: song, chordMode: true));
      expect(find.text('D'), findsWidgets);
      expect(find.text('Em'), findsNothing);

      await tester.tap(find.byTooltip('Mais opções da leitura'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Versão da cifra: Original'));
      await tester.pumpAndSettle();
      // Quem não lidera não cria versão.
      expect(find.text('Nova versão a partir desta'), findsNothing);
      await tester.tap(find.text('Correção'));
      await tester.pumpAndSettle();
      expect(find.text('Em'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Linha alterada nesta versão')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Mais opções da leitura'));
      await tester.pumpAndSettle();
      expect(find.text('Versão da cifra: Correção'), findsOneWidget);
    });

    testWidgets('na escala abre na versão escolhida para todos',
        (tester) async {
      await _open(
        tester,
        const EventLyricsScreen(
          teamId: 'equipe',
          songs: [
            EventSong(
              songId: '1',
              serviceId: 'culto',
              title: 'Digno',
              key: 'D',
              chordVersionId: 'v1',
            ),
          ],
          initialIndex: 0,
          chordMode: true,
        ),
        overrides: [
          songProvider.overrideWith(
            (ref, args) async =>
                const CachedValue(fromCache: false, data: song),
          ),
        ],
      );
      expect(find.text('Em'), findsOneWidget);
      await tester.tap(find.byTooltip('Mais opções da leitura'));
      await tester.pumpAndSettle();
      expect(find.text('Versão da cifra: Correção'), findsOneWidget);
    });
  });
}
