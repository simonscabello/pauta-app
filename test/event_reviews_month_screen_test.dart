import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/event_reviews/data/event_review_repository.dart';
import 'package:louvor_app/features/event_reviews/domain/event_review.dart';
import 'package:louvor_app/features/event_reviews/presentation/event_reviews_month_screen.dart';
import 'package:louvor_app/features/team/data/team_repository.dart';
import 'package:louvor_app/features/team/domain/team_models.dart';
import 'package:timezone/data/latest.dart' as tzdata;

/// Um mês por vez: o acúmulo antigo existe, mas não vira uma pilha.
void main() {
  setUpAll(() async {
    tzdata.initializeTimeZones();
    await initializeDateFormatting('pt_BR');
  });

  Future<List<String>> pump(
    WidgetTester tester, {
    required String? month,
    Map<String, List<PendingReview>> byFrom = const {},
  }) async {
    final asked = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          teamProvider.overrideWith(
            (ref, id) async =>
                Team(id: id, name: 'Equipe', timezone: 'America/Sao_Paulo'),
          ),
          pendingReviewsInMonthProvider.overrideWith((ref, key) async {
            asked.add(key.from);
            return byFrom[key.from] ?? const [];
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: EventReviewsMonthScreen(teamId: 't1', initialMonth: month),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return asked;
  }

  testWidgets('lista as do mês pedido e volta mês a mês', (tester) async {
    final asked = await pump(
      tester,
      month: '2025-11',
      byFrom: {
        '2025-11-01': [
          PendingReview(
            eventId: 'e2',
            startsAt: DateTime.utc(2025, 11, 23, 12),
            title: 'Ceia',
          ),
          PendingReview(eventId: 'e1', startsAt: DateTime.utc(2025, 11, 9, 12)),
        ],
      },
    );

    expect(asked, ['2025-11-01']);
    expect(find.text('Novembro 2025'), findsOneWidget);
    expect(find.text('2 para avaliar'), findsOneWidget);
    expect(find.text('Domingo, 23 de novembro de 2025'), findsOneWidget);
    expect(find.text('Ceia'), findsOneWidget);

    await tester.tap(find.byTooltip('Mês anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Outubro 2025'), findsOneWidget);
    expect(find.text('Nada para avaliar em outubro.'), findsOneWidget);
    // O vazio leva ao mês de antes, sem precisar achar a seta.
    await tester.tap(find.text('Ver setembro'));
    await tester.pumpAndSettle();
    expect(find.text('Setembro 2025'), findsOneWidget);
  });

  testWidgets('no mês atual não há próximo mês', (tester) async {
    final now = DateTime.now();
    await pump(tester, month: null);

    final next = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Próximo mês'),
        matching: find.byType(IconButton),
      ),
    );
    expect(next.onPressed, isNull);
    expect(
      find.textContaining('${now.year}'),
      findsOneWidget,
    );
  });
}
