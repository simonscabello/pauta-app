import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/storage/read_cache.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/auth/application/auth_controller.dart';
import 'package:louvor_app/features/auth/domain/auth_models.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/metronome/presentation/event_click_screen.dart';
import 'package:louvor_app/features/songs/data/song_repository.dart';
import 'package:louvor_app/features/songs/domain/song_models.dart';
import 'package:louvor_app/features/songs/presentation/lyrics_reader.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('pauta/metronome');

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

const _songs = [
  EventSong(songId: '1', serviceId: 'culto', title: 'Primeira'),
  EventSong(songId: '2', serviceId: 'culto', title: 'Segunda'),
];

void main() {
  late List<String> calls;

  setUp(() {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'supported' => true,
        'play' => true,
        'outputs' => <String>[],
        _ => null,
      };
    });
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );

  Future<void> open(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final shared = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(shared),
          // A primeira com o BPM da equipe e a letra; a segunda sem BPM.
          songProvider.overrideWith(
            (ref, args) async => CachedValue(
              fromCache: false,
              data: args.songId == '1'
                  ? Song(
                      id: '1',
                      title: 'Primeira',
                      tempoBpm: 72,
                      timeSignature: '3/4',
                      // Comprida, para haver o que rolar.
                      lyrics: 'Canto ao Rei${'\nverso' * 120}',
                    )
                  : const Song(id: '2', title: 'Segunda'),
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
                  const TeamSummary(
                    membershipId: 'm1',
                    teamId: 'equipe',
                    name: 'Louvor',
                    role: 'MEMBER',
                    displayName: 'Simon',
                  ),
                ],
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const EventClickScreen(
            teamId: 'equipe',
            songs: _songs,
            initialIndex: 0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('passa pelas músicas do culto e troca de música para o click',
      (tester) async {
    await open(tester, const Size(800, 1600));

    expect(find.text('Primeira'), findsOneWidget);
    expect(find.text('1 de 2 · 3/4 · A seguir: Segunda'), findsOneWidget);
    expect(find.text('72'), findsOneWidget);
    // Estreito (celular, tablet em pé), a letra fica no leitor, não aqui.
    expect(find.textContaining('Canto ao Rei'), findsNothing);

    await tester.tap(find.text('Tocar'));
    await tester.pumpAndSettle();
    expect(calls, contains('play'));

    calls.clear();
    await tester.tap(find.byTooltip('Próxima música'));
    await tester.pumpAndSettle();
    expect(calls, contains('stop'));
    expect(find.text('Segunda'), findsOneWidget);
    expect(find.text('2 de 2 · 4/4 · Última música'), findsOneWidget);
    expect(
      find.text(
        'Esta música ainda não tem BPM. Quem lidera a equipe grava na música.',
      ),
      findsOneWidget,
    );
    final next = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Próxima música'),
        matching: find.byType(IconButton),
      ),
    );
    expect(next.onPressed, isNull);

    await tester.tap(find.byTooltip('Música anterior'));
    await tester.pumpAndSettle();
    expect(find.text('72'), findsOneWidget);
  });

  testWidgets('no tablet deitado (barra lateral aberta: ~880 para a tela) a letra fica ao lado',
      (tester) async {
    await open(tester, const Size(880, 800));

    expect(find.text('72'), findsOneWidget);
    expect(find.text('Letra'), findsOneWidget);
    expect(find.textContaining('Canto ao Rei'), findsOneWidget);

    // A letra rola sozinha, como no leitor.
    await tester.tap(find.byTooltip('Rolar sozinho'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byTooltip('Pausar a rolagem'), findsOneWidget);
    final lyrics = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(AutoScrollList),
        matching: find.byType(Scrollable),
      ).first, // a lista; a letra selecionável tem a sua por dentro
    );
    expect(lyrics.position.pixels, greaterThan(0));
    await tester.tap(find.byTooltip('Pausar a rolagem'));
    await tester.pump();
    expect(find.byTooltip('Rolar sozinho'), findsOneWidget);

    // Arrastar a letra para o lado troca de música, como no leitor.
    final center = tester.getCenter(find.byType(AutoScrollList));
    await tester.dragFrom(center, const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(find.text('Segunda'), findsOneWidget);
    await tester.dragFrom(center, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(find.text('Primeira'), findsOneWidget);
  });
}
