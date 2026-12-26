import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/core/network/dio_client.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/copilots/data/copilot_repository.dart';
import 'package:louvor_app/features/copilots/domain/copilot_models.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';
import 'package:louvor_app/features/events/domain/schedule_share_text.dart';
import 'package:louvor_app/features/events/domain/service_moments.dart';
import 'package:louvor_app/features/events/presentation/setlist_form_screen.dart';
import 'package:louvor_app/features/songs/data/song_repository.dart';
import 'package:louvor_app/features/suggestions/data/suggestion_repository.dart';
import 'package:louvor_app/features/suggestions/domain/song_suggestion.dart';
import 'package:louvor_app/features/team/data/team_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;

/// Oração, avisos e pregação entre as músicas da escala.
void main() {
  setUpAll(() async {
    tzdata.initializeTimeZones();
    await initializeDateFormatting('pt_BR');
  });

  group('mergeServiceOrder', () {
    EventSong song(String id) =>
        EventSong(songId: id, serviceId: 'sv1', title: id);
    EventServiceItem item(int after, String label) =>
        EventServiceItem(serviceId: 'sv1', label: label, afterSongs: after);
    String nome(ServiceEntry entry) => switch (entry) {
          EventSong() => entry.title,
          EventServiceItem() => '[${entry.label}]',
        };

    test('cada item entra depois das músicas dele, e volta igual ao gravar', () {
      final ordem = mergeServiceOrder(
        [song('A'), song('B')],
        [item(0, 'Oração'), item(1, 'Avisos'), item(1, 'Leitura')],
      );
      expect(ordem.map(nome), ['[Oração]', 'A', '[Avisos]', '[Leitura]', 'B']);
      expect(serviceItemsOf(ordem).map((i) => i.afterSongs), [0, 1, 1]);
    });

    test('o que passou do fim fica no fim, uma vez só', () {
      expect(
        mergeServiceOrder([song('A')], [item(5, 'Pregação')]).map(nome),
        ['A', '[Pregação]'],
      );
      expect(
        mergeServiceOrder([], [item(2, 'Pregação')]).map(nome),
        ['[Pregação]'],
      );
    });
  });

  test('o texto traz os itens no lugar deles', () {
    expect(
      buildScheduleShareText(_event()),
      contains(
        '*Ordem do culto*\n\n*Oração*\n\n* Aclame ao Senhor\n\n'
        '*Pregação:* Pr. João\n\n* Porque Ele Vive',
      ),
    );
    expect(
      buildScheduleShareText(_event(songs: const [])),
      contains(
        '*Ordem do culto*\n\n*Oração*\n\n*Pregação:* Pr. João\n\n'
        'Músicas: ainda não escolhidas.',
      ),
    );
  });

  testWidgets('põe, tira e grava os itens com a posição entre as músicas',
      (tester) async {
    final enviados = <Object?>[];
    await _pumpEditor(tester, enviados);

    // O número conta músicas, e não linhas.
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsNothing);

    await tester.tap(find.text('Oração, avisos…'));
    await tester.pumpAndSettle();
    // Sem nome não dá para adicionar.
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Adicionar'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'Avisos'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, ' Acampamento ');
    await tester.tap(find.widgetWithText(FilledButton, 'Adicionar'));
    await tester.pumpAndSettle();
    expect(find.text('Acampamento'), findsOneWidget);

    await tester.tap(find.byTooltip('Tirar Oração do culto'));
    await tester.pumpAndSettle();

    // O escudo de chegada segura o primeiro toque em "Salvar".
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 700)),
    );
    await tester.tap(find.text('Salvar músicas'));
    await tester.pumpAndSettle();

    final corpo = enviados.single! as Map<String, dynamic>;
    expect(corpo['items'], [
      {
        'serviceId': 'sv1',
        'afterSongs': 1,
        'label': 'Pregação',
        'note': 'Pr. João',
      },
      {
        'serviceId': 'sv1',
        'afterSongs': 2,
        'label': 'Avisos',
        'note': 'Acampamento',
      },
    ]);
    expect((corpo['songs'] as List).length, 2);
  });

  testWidgets('cabe em 320 px com a fonte em 1,3', (tester) async {
    tester.view.physicalSize = const Size(320, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpEditor(tester, [], escalaDaFonte: 1.3);
    await tester.tap(find.text('Pregação'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(FilledButton, 'Aplicar'), findsOneWidget);
  });
}

Event _event({
  List<String> songs = const ['Aclame ao Senhor', 'Porque Ele Vive'],
}) =>
    Event.fromJson({
      'id': 'e1',
      'teamId': 't1',
      'startsAt': '2026-08-16T12:00:00.000Z',
      'status': 'PUBLISHED',
      'timezone': 'America/Sao_Paulo',
      'services': [
        {'id': 'sv1', 'label': 'Culto', 'startsAt': '2026-08-16T12:00:00.000Z'},
      ],
      'assignments': <Object>[],
      'songs': [
        for (final title in songs)
          {'songId': title, 'serviceId': 'sv1', 'title': title},
      ],
      'serviceItems': [
        {'serviceId': 'sv1', 'afterSongs': 0, 'label': 'Oração', 'note': null},
        {
          'serviceId': 'sv1',
          'afterSongs': 1,
          'label': 'Pregação',
          'note': 'Pr. João',
        },
      ],
    });

Future<void> _pumpEditor(
  WidgetTester tester,
  List<Object?> enviados, {
  double escalaDaFonte = 1,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  // Guarda o corpo e recusa: a tela mostra o erro e continua aberta.
  final dio = Dio()
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.method == 'PUT') enviados.add(options.data);
          handler.reject(DioException(requestOptions: options));
        },
      ),
    );
  addTearDown(dio.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dioProvider.overrideWithValue(dio),
        sharedPreferencesProvider.overrideWithValue(prefs),
        aiFeaturesProvider.overrideWith((ref, teamId) async => AiFeatures.none),
        eventSuggestionsProvider('e1')
            .overrideWith((ref) => const EventSuggestions(date: '2026-08-16')),
        songHistoryProvider.overrideWith((ref, teamId) async => const {}),
        serviceMomentsProvider.overrideWith(
          (ref, teamId) async => fallbackTeamMoments(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(escalaDaFonte)),
          child: child!,
        ),
        home: SetlistFormScreen(teamId: 't1', eventId: 'e1', event: _event()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
