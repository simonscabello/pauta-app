import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/storage/read_cache.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/core/theme/app_icons.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/auth/application/auth_controller.dart';
import 'package:louvor_app/features/auth/domain/auth_models.dart';
import 'package:louvor_app/features/events/data/event_repository.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/songs/data/song_repository.dart';
import 'package:louvor_app/features/songs/domain/song_models.dart';
import 'package:louvor_app/features/songs/presentation/lyrics_reader.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(super.ref, this._initial) {
    state = _initial;
  }

  final AuthState _initial;

  @override
  Future<void> bootstrap() async {
    state = _initial;
  }
}

/// A escala no servidor, reduzida ao tom da única música.
class _Escala extends EventRepository {
  _Escala(ReadCache cache) : super(Dio(), cache);

  String? key = 'D';
  final saved = <String?>[];

  @override
  Future<Map<String, LiveSong>> liveSongs(String eventId) async => {
        'culto:1': (key: key, hasChordVersion: false, chordVersionId: null),
      };

  @override
  Future<void> setSongKey(String eventId, EventSong song, String? key) async {
    saved.add(key);
    this.key = key;
  }
}

Future<_Escala> _openReader(
  WidgetTester tester, {
  required String role,
  String? ministerMembershipId,
  List<EventSong> songs = const [
    EventSong(songId: '1', serviceId: 'culto', title: 'Primeira', key: 'D'),
  ],
}) async {
  SharedPreferences.setMockInitialValues({});
  final escala = _Escala(ReadCache(await SharedPreferences.getInstance()));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        eventRepositoryProvider.overrideWithValue(escala),
        // A escala aberta embaixo do leitor: é ela que diz quem ministra.
        eventProvider.overrideWith(
          (ref, eventId) async => CachedValue(
            fromCache: false,
            data: Event.fromJson({
              'id': eventId,
              'teamId': 'equipe',
              'startsAt': '2026-08-16T12:00:00.000Z',
              'status': 'PUBLISHED',
              'timezone': 'America/Sao_Paulo',
              'services': [],
              'assignments': [],
              'songs': [],
              if (ministerMembershipId != null)
                'minister': {
                  'membershipId': ministerMembershipId,
                  'displayName': 'Simon',
                },
            }),
          ),
        ),
        songProvider.overrideWith(
          (ref, args) async => CachedValue(
            fromCache: false,
            data: Song(
              id: args.songId,
              title: 'Primeira',
              chordsKey: 'D',
              chords: '[A]Canto',
            ),
          ),
        ),
        authControllerProvider.overrideWith(
          (ref) => _FakeAuthController(
            ref,
            AuthState.signedIn(
              const AuthUser(
                id: '1',
                name: 'Simon',
                email: 'simon@teste.com',
                mustChangePassword: false,
              ),
              [
                TeamSummary(
                  membershipId: 'm1',
                  teamId: 'equipe',
                  name: 'Louvor',
                  role: role,
                  displayName: 'Simon',
                ),
              ],
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: EventLyricsScreen(
          teamId: 'equipe',
          eventId: 'escala',
          songs: songs,
          initialIndex: 0,
          chordMode: true,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return escala;
}

/// Sobe [steps] meios tons pelo painel do Tom e fecha o painel, para a grade
/// de tons não se confundir com os acordes da cifra.
Future<void> _raise(WidgetTester tester, int steps) async {
  await tester.tap(find.byIcon(AppIcons.arrowsDownUp));
  await tester.pumpAndSettle();
  for (var i = 0; i < steps; i++) {
    await tester.tap(find.byTooltip('Subir meio tom'));
  }
  await tester.tap(find.byTooltip('Fechar o tom'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('o tom muda no servidor e a cifra aberta acompanha',
      (tester) async {
    final escala = await _openReader(tester, role: 'MEMBER');
    expect(find.text('A'), findsOneWidget);

    // A transposição pessoal vale até o tom combinado mudar.
    await _raise(tester, 1);
    expect(find.text('Tom Eb'), findsOneWidget);
    expect(find.text('Bb'), findsOneWidget);
    expect(find.textContaining('para todos'), findsNothing);

    escala.key = 'F';
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('Tom mudou para F.'), findsOneWidget);
    expect(find.text('Tom F'), findsOneWidget);
    expect(find.text('C'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('quem lidera grava para todos o tom que acertou no ensaio',
      (tester) async {
    final escala = await _openReader(tester, role: 'LEADER');
    expect(find.textContaining('para todos'), findsNothing);

    await _raise(tester, 2);
    await tester.tap(find.text('Usar E para todos'));
    await tester.pumpAndSettle();
    expect(escala.saved, ['E']);
    expect(find.text('Tom E para todos nesta escala.'), findsOneWidget);
    expect(find.textContaining('Usar '), findsNothing);

    // A consulta seguinte devolve o tom que ele mesmo gravou: nada a avisar.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.textContaining('Tom mudou'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('quem ministra a escala também grava o tom para todos',
      (tester) async {
    final escala = await _openReader(
      tester,
      role: 'MEMBER',
      ministerMembershipId: 'm1',
    );

    await _raise(tester, 1);
    await tester.tap(find.text('Usar Eb para todos'));
    await tester.pumpAndSettle();
    expect(escala.saved, ['Eb']);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a rolagem automática anda, pausa no toque e guarda a velocidade',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: SongLyricsScreen(
            song: Song(
              id: '1',
              title: 'Longa',
              lyrics: List.generate(200, (i) => 'Linha $i').join('\n'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    double offset() =>
        tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;

    // Rolagem abre o painel e já rola, como era o botão de tocar.
    await tester.tap(find.text('Rolagem'));
    await tester.pump();
    expect(find.byTooltip('Pausar a rolagem'), findsOneWidget);
    await tester.drag(find.byType(Slider), const Offset(400, 0));
    await tester.pump();
    expect(prefs.getInt('lyrics_scroll_speed'), 3);

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    final rolou = offset();
    expect(rolou, greaterThan(0));

    final toque = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await toque.up();
    expect(offset(), rolou);
    // Pausou, e o painel ficou para retomar; fechar volta à barra.
    expect(find.byTooltip('Rolar sozinho'), findsOneWidget);
    await tester.tap(find.byTooltip('Fechar a rolagem'));
    await tester.pumpAndSettle();
    expect(find.text('Rolagem'), findsOneWidget);
  });

  testWidgets('a barra traz o click só onde há motor',
      (tester) async {
    const channel = MethodChannel('pauta/metronome');
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    Future<void> open({required bool engine}) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'supported' ? engine : null,
      );
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          // Uma ProviderScope nova por abertura: o "tem motor?" é lido uma vez.
          key: UniqueKey(),
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const SongLyricsScreen(
              song: Song(
                id: '1',
                title: 'Com click',
                lyrics: 'Linha',
                tempoBpm: 72,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await open(engine: true);
    expect(find.byTooltip('Tocar o click'), findsOneWidget);
    expect(find.text('72'), findsOneWidget);

    await open(engine: false);
    expect(find.byTooltip('Tocar o click'), findsNothing);
    expect(find.text('Rolagem'), findsOneWidget);
    expect(find.text('Opções'), findsOneWidget);
    // Na letra não há Tom: ele é da cifra.
    expect(find.byIcon(AppIcons.arrowsDownUp), findsNothing);
  });

  testWidgets('a barra some ao tocar e ao descer, e volta no topo e no fim',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: SongLyricsScreen(
            song: Song(
              id: '1',
              title: 'Longa',
              lyrics: List.generate(200, (i) => 'Linha $i').join('\n'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final bar = find.text('Rolagem').hitTestable();
    final list = find.byType(ListView);
    expect(bar, findsOneWidget);

    // Um toque na letra esconde; outro traz de volta.
    await tester.tap(list);
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    await tester.tap(list);
    await tester.pumpAndSettle();
    expect(bar, findsOneWidget);

    // Descer esconde; subir um pouco não traz; chegar ao topo traz.
    await tester.drag(list, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    await tester.drag(list, const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    await tester.drag(list, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(bar, findsOneWidget);

    // No fim da música ela volta também: é onde se procura a próxima.
    await tester.drag(list, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    await tester.fling(list, const Offset(0, -20000), 20000);
    await tester.pumpAndSettle();
    expect(bar, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('anterior e próxima no alto, e o nome da próxima no fim',
      (tester) async {
    // O S23: 360 de largura, com Tom, Rolagem e Opções na barra.
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _openReader(
      tester,
      role: 'MEMBER',
      songs: const [
        EventSong(songId: '1', serviceId: 'culto', title: 'Primeira', key: 'D'),
        EventSong(
          songId: '2',
          serviceId: 'culto',
          title: 'Teu Amor Não Falha',
          key: 'G',
        ),
      ],
    );
    expect(find.byTooltip('Anterior: Primeira'), findsNothing);
    await tester.tap(find.text('Próxima: Teu Amor Não Falha'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 de 2'), findsOneWidget);
    expect(find.textContaining('Próxima:'), findsNothing);
    await tester.tap(find.byTooltip('Anterior: Primeira'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 de 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Próxima: Teu Amor Não Falha'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 de 2'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('o painel do Tom vai direto a um tom e volta ao combinado',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: SongLyricsScreen(
            song: Song(
              id: '1',
              title: 'Canto',
              chordsKey: 'D',
              defaultKey: 'D',
              chords: '[A]Canto',
            ),
            chordMode: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Finder chord(String name) => find.descendant(
          of: find.byType(ChordSheetView),
          matching: find.text(name),
        );
    IconButton reset() => tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, AppIcons.arrowCounterClockwise),
        );

    await tester.tap(find.text('Tom D'));
    await tester.pumpAndSettle();
    // Sem mexer, não há o que desfazer.
    expect(reset().onPressed, isNull);

    await tester.tap(find.bySemanticsLabel('G maior'));
    await tester.pumpAndSettle();
    expect(chord('D'), findsOneWidget);
    expect(reset().onPressed, isNotNull);

    // De um tom escolhido a outro, sem voltar ao combinado.
    await tester.tap(find.bySemanticsLabel('B bemol maior'));
    await tester.pumpAndSettle();
    expect(chord('F'), findsOneWidget);

    await tester.tap(find.byTooltip('Voltar ao tom combinado'));
    await tester.tap(find.byTooltip('Fechar o tom'));
    await tester.pumpAndSettle();
    expect(find.text('Tom D'), findsOneWidget);
    expect(chord('A'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
