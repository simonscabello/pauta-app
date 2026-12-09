import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/profile/data/calendar_feed_repository.dart';
import 'package:louvor_app/features/profile/presentation/calendar_feed_screen.dart';

class _FakeFeed extends CalendarFeedRepository {
  _FakeFeed({this.active = false}) : super(Dio());

  bool active;
  int created = 0;
  int revoked = 0;

  @override
  Future<({bool active, DateTime? createdAt})> status() async =>
      (active: active, createdAt: active ? DateTime(2026, 12, 9) : null);

  @override
  Future<String> create() async {
    created++;
    active = true;
    return calendarFeedUrl('tok$created');
  }

  @override
  Future<void> revoke() async {
    revoked++;
    active = false;
  }
}

Future<void> _pump(WidgetTester tester, _FakeFeed feed) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [calendarFeedRepositoryProvider.overrideWithValue(feed)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const CalendarFeedScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('gera o link e o mostra uma vez, com onde colar',
      (tester) async {
    final feed = _FakeFeed();
    await _pump(tester, feed);

    expect(find.text('Desligar o link'), findsNothing);
    await tester.tap(find.text('Gerar link'));
    await tester.pumpAndSettle();

    expect(feed.created, 1);
    expect(find.text(calendarFeedUrl('tok1')), findsOneWidget);
    expect(find.text('Google Agenda'), findsOneWidget);
    expect(calendarFeedUrl('tok1'), endsWith('/calendario/tok1.ics'));
  });

  testWidgets('link já ligado não mostra o endereço e pode ser desligado',
      (tester) async {
    final feed = _FakeFeed(active: true);
    await _pump(tester, feed);

    expect(find.text('Link ligado'), findsOneWidget);
    expect(find.textContaining('/calendario/'), findsNothing);

    await tester.tap(find.text('Desligar o link'));
    await tester.pumpAndSettle();
    // O diálogo repete o rótulo no botão de confirmar.
    await tester.tap(find.text('Desligar o link').last);
    await tester.pumpAndSettle();

    expect(feed.revoked, 1);
    expect(find.text('Gerar link'), findsOneWidget);
  });
}
