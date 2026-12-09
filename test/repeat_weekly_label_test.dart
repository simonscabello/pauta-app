import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:louvor_app/features/unavailability/presentation/multi_date_picker.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  test('"toda quarta", "todo sábado", até doze semanas depois', () {
    // 9/12/2026 é quarta; doze semanas depois, 3/3/2027.
    expect(
      repeatWeeklyLabel(DateTime(2026, 12, 9)),
      'Repetir toda quarta até 3/3',
    );
    expect(
      repeatWeeklyLabel(DateTime(2026, 12, 12)),
      'Repetir todo sábado até 6/3',
    );
    expect(
      repeatWeeklyLabel(DateTime(2026, 12, 13)),
      'Repetir todo domingo até 7/3',
    );
  });
}
