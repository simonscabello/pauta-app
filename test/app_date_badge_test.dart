import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/shared/widgets/app_date_badge.dart';

void main() {
  // O "27" aparecia como "2" com a fonte no máximo (visto em 12/2026).
  testWidgets('a fonte aumentada não corta o dia', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Center(
            child: AppDateBadge(weekday: 'DOM', day: '27', month: 'DEZ'),
          ),
        ),
      ),
    );

    final bloco = tester.getRect(find.byType(AppDateBadge));
    for (final texto in ['DOM', '27', 'DEZ']) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(texto));
      expect(paragraph.size.width, paragraph.getMaxIntrinsicWidth(1000));
      final rect = tester.getRect(find.text(texto));
      expect(rect.left, greaterThanOrEqualTo(bloco.left));
      expect(rect.right, lessThanOrEqualTo(bloco.right));
    }
  });
}
