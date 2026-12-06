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
}
