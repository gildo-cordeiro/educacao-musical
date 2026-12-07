import 'package:escola_musica/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseDecimal', () {
    test('accepts comma or dot as decimal separator', () {
      expect(parseDecimal('70,50'), 70.5);
      expect(parseDecimal('70.50'), 70.5);
      expect(parseDecimal(' 60 '), 60);
    });

    test('returns null for empty or invalid text', () {
      expect(parseDecimal(''), isNull);
      expect(parseDecimal(null), isNull);
      expect(parseDecimal('abc'), isNull);
    });
  });

  test('toDbDate keeps only the date part', () {
    expect(toDbDate(DateTime(2027, 2, 5, 14, 30)), '2027-02-05');
  });

  test('formatCurrency uses Brazilian format', () {
    expect(formatCurrency(1234.5), contains('1.234,50'));
  });

  test('formatDecimalInput uses a comma and two decimals', () {
    expect(formatDecimalInput(70), '70,00');
    expect(formatDecimalInput(60.5), '60,50');
  });

  test('formatDateTime shows date and time', () {
    expect(formatDateTime(DateTime(2027, 2, 5, 14, 30)), '05/02/2027 às 14:30');
  });

  test('formatSlotTime shows the weekday and the start time without seconds', () {
    expect(formatSlotTime({'weekday': 1, 'start_time': '14:00:00'}), 'Segunda 14:00');
    expect(formatSlotTime({'weekday': 0, 'start_time': '09:30:00'}), 'Domingo 09:30');
    expect(formatHourMinute(7, 5), '07:05');
  });

  test('formatMonth and addMonths cross the year', () {
    expect(formatMonth(DateTime(2027, 3)), 'Março de 2027');
    expect(addMonths(DateTime(2026, 12), 1), DateTime(2027, 1));
    expect(addMonths(DateTime(2027, 1), -1), DateTime(2026, 12));
    expect(monthStart(DateTime(2027, 3, 31, 22)), DateTime(2027, 3));
  });
}
